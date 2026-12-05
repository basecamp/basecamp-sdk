# frozen_string_literal: true

require "stringio"

module Basecamp
  # A request body that need not sit in memory (SPEC §13 "Request Executor",
  # "Bodies"). JSON operations always hand an executor bytes; the raw-body
  # uploads (+attachments.create+, +campfires.create_upload+) also take a
  # RequestBody as their +data:+, built from a file or a stream, so a large
  # upload is read as it is sent and its progress can reach the caller.
  #
  # @example Upload a file with progress
  #   body = Basecamp::RequestBody.file("/path/to/report.pdf",
  #     on_progress: ->(sent, total) { puts "#{sent}/#{total}" })
  #   account.attachments.create(data: body, content_type: "application/pdf", name: "report.pdf")
  #
  # @example Upload from a stream factory (called again for each resend)
  #   body = Basecamp::RequestBody.stream(length: size) { storage.open(key) }
  class RequestBody
    # @return [Symbol] :bytes, :file or :stream
    attr_reader :kind

    # @return [String, nil] the MIME type; the operation's content_type wins when it has one
    attr_reader :content_type

    # @return [Integer, nil] length in bytes, when known
    attr_reader :length

    # @return [#call, nil] called with (sent, total) as the body is sent
    attr_reader :on_progress

    # @return [String, nil] the file path of a :file body
    attr_reader :path

    # A body held in memory.
    # @param data [String]
    # @return [RequestBody]
    def self.bytes(data, content_type: nil, on_progress: nil)
      raise UsageError.new("RequestBody.bytes needs a String") unless data.is_a?(String)

      new(kind: :bytes, data: data.b.freeze, length: data.bytesize, content_type: content_type,
        on_progress: on_progress)
    end

    # A body read from a file as it is sent; opened again for each resend.
    # @param path [String, Pathname]
    # @return [RequestBody]
    def self.file(path, content_type: nil, on_progress: nil)
      path = path.to_s
      raise UsageError.new("RequestBody.file: no readable file at the given path") unless File.file?(path)

      new(kind: :file, path: path, length: File.size(path), content_type: content_type, on_progress: on_progress)
    end

    # A body read from a stream as it is sent. The block opens the stream and
    # is called again for each resend, so it must return a fresh IO each time.
    # @param length [Integer, nil] bytes, when known
    # @yieldreturn [#read] the stream
    # @return [RequestBody]
    def self.stream(length: nil, content_type: nil, on_progress: nil, &open)
      raise UsageError.new("RequestBody.stream needs a block that opens the stream") unless open
      raise UsageError.new("RequestBody length must be a non-negative Integer") \
        unless length.nil? || (length.is_a?(Integer) && length >= 0)

      new(kind: :stream, opener: open, length: length, content_type: content_type, on_progress: on_progress)
    end

    # The +data:+ a raw upload was given, as a RequestBody: a String is bytes,
    # a RequestBody is itself, and an IO is a stream that can be sent once
    # (or again after a rewind, when it can rewind).
    # @api private
    def self.coerce(data)
      case data
      when RequestBody then data
      when String then bytes(data)
      else
        raise UsageError.new("upload data must be a String, an IO or a Basecamp::RequestBody") \
          unless data.respond_to?(:read)

        # Sent from where it stands: the bytes left past its position, and a
        # resend seeks back there rather than to the start.
        # A pipe, socket or $stdin defines #pos but cannot seek: it is sent
        # once, chunked, from where it stands.
        start = seekable_position(data)
        size = start && data.respond_to?(:size) ? data.size : nil
        length = if size.is_a?(Integer)
          start.is_a?(Integer) ? size - start : size
        end
        opened = false
        body = stream(length: length&.negative? ? nil : length) do
          if opened && start.is_a?(Integer) && data.respond_to?(:seek)
            data.seek(start)
          elsif opened
            raise UsageError.new("upload data is an IO that cannot seek back, so it cannot be resent")
          end
          opened = true
          data
        end
        # The caller's own IO: whoever sends it leaves it open, as Net::HTTP
        # always has for an IO body. It can be resent only when the opener
        # above can seek it back to where it stood: the same test, so a pipe
        # (which answers #rewind but cannot seek) is never offered a resend.
        body.instance_variable_set(:@borrowed, true)
        body.instance_variable_set(:@rewindable, start.is_a?(Integer) && data.respond_to?(:seek))
        body
      end
    end

    # The IO's position when it can seek, else nil.
    # @api private
    def self.seekable_position(data)
      data.respond_to?(:pos) && data.respond_to?(:seek) ? data.pos : nil
    rescue Errno::ESPIPE
      nil
    end
    private_class_method :seekable_position

    # @api private
    def initialize(kind:, length:, content_type:, on_progress:, data: nil, path: nil, opener: nil)
      raise UsageError.new("RequestBody on_progress must respond to #call") \
        unless on_progress.nil? || on_progress.respond_to?(:call)

      @kind = kind
      @data = data
      @path = path
      @opener = opener
      @length = length
      @content_type = content_type
      @on_progress = on_progress
    end

    # @return [Boolean] whether the body is held in memory
    def bytes?
      kind == :bytes
    end

    # The bytes of a :bytes body; nil for a file or stream.
    # @return [String, nil]
    def data
      @data
    end

    # A fresh stream over the body, positioned at its start. The caller
    # closes it. A :stream body calls its opener each time.
    # @return [#read]
    def open
      case kind
      when :bytes then StringIO.new(@data)
      when :file then File.open(@path, "rb")
      else @opener.call
      end
    end

    # The whole body as a String, for an executor whose runtime wants bytes.
    # Reads a file or stream into memory: prefer {#open} for large bodies.
    # Reports progress once, at the end, when +on_progress+ is set.
    # @return [String]
    def read_all
      result = if bytes?
        @data
      else
        io = open
        begin
          io.read.to_s.b
        ensure
          io.close if close_after_send? && io.respond_to?(:close)
        end
      end
      on_progress&.call(result.bytesize, length || result.bytesize)
      result
    end

    # Whether the body can be sent again from its first byte: always for
    # bytes, a file and a stream factory; for a caller's IO, only when it had
    # a position and can seek back to it.
    # @api private
    def replayable?
      !@borrowed || @rewindable == true
    end

    # Whether whoever sends an opened stream closes it afterwards: true for a
    # file and a stream factory's stream, false for an IO the caller passed in.
    # @return [Boolean]
    def close_after_send?
      !bytes? && !@borrowed
    end

    # The same body under another content type.
    # @api private
    def with_content_type(content_type)
      copy = dup
      copy.instance_variable_set(:@content_type, content_type)
      copy
    end

    # The same body with another length and progress callback: what the
    # attachments upload composite sends, once it has settled the byte size
    # it declared to the create and wrapped the caller's callback.
    # @api private
    def with_length_and_progress(length, on_progress)
      copy = dup
      copy.instance_variable_set(:@length, length)
      copy.instance_variable_set(:@on_progress, on_progress)
      copy
    end

    # A reader over an opened body that reports progress as it is read, for
    # Net::HTTP's body_stream (which reads through IO.copy_stream).
    # @api private
    class ProgressReader
      def initialize(io, total:, on_progress:)
        @io = io
        @total = total
        @on_progress = on_progress
        @sent = 0
      end

      def read(length = nil, outbuf = nil)
        chunk = outbuf ? @io.read(length, outbuf) : @io.read(length)
        if chunk && !chunk.empty?
          @sent += chunk.bytesize
          @on_progress&.call(@sent, @total)
        end
        chunk
      end

      def readpartial(length, outbuf = nil)
        chunk = read(length, outbuf)
        raise EOFError if chunk.nil? || (length&.positive? && chunk.empty?)

        chunk
      end

      def close
        @io.close if @io.respond_to?(:close)
      end
    end
  end
end
