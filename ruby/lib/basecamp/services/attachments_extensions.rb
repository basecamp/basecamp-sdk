# frozen_string_literal: true

require "digest"
require "pathname"

module Basecamp
  module Services
    # The attachments upload composite, prepended onto the generated
    # {AttachmentsService} (see the +on_load+ hook in +basecamp.rb+).
    #
    # SPEC §18 "Attachment Uploads": +create_direct_upload+ stages an attachment
    # awaiting its file, then +upload_direct_upload+ PUTs the bytes to that
    # attachment's sgid route on the client's own base URL. The create also
    # answers a +direct_upload.url+, which is never followed: bc3 serves the sgid
    # route on every host, so the bytes and the Authorization header never leave
    # the configured origin. Both calls are the generated methods, so hooks see
    # CreateDirectUpload and UploadDirectUpload under their own identities.
    module AttachmentsExtensions
      # The hints bc3's bodyless refusals get, word for word across the SDKs.
      STORAGE_LIMIT_HINT = "The account has reached its storage limit. Free up space or upgrade before uploading."
      UPLOAD_GONE_HINT = "This direct upload can't take a file: its 24 hours to upload have passed, " \
        "or it no longer exists. Start a new upload."
      UPLOAD_REFUSED_HINT = "This direct upload already holds a file, or you can't upload to it. Start a new upload."

      # How much of a source the Content-MD5 pass reads at a time.
      MD5_CHUNK_SIZE = 64 * 1024

      # The Content-MD5 (RFC 1864) of what +io+ yields: the base64 of the
      # 16-byte MD5, padded. Reads +io+ to its end in chunks and leaves it
      # open; a chunk of any size, even one byte, is fine.
      # @api private
      # @param io [#read]
      # @return [String]
      def self.content_md5(io)
        digest = Digest::MD5.new
        while (chunk = io.read(MD5_CHUNK_SIZE))
          digest.update(chunk)
        end
        digest.base64digest
      end

      # The content type a filename's extension names, for a caller who gave
      # none. bc3 sniffs the type itself, so an unknown extension is sent as
      # application/octet-stream rather than guessed at.
      CONTENT_TYPES = {
        ".png" => "image/png", ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg", ".gif" => "image/gif",
        ".webp" => "image/webp", ".heic" => "image/heic", ".svg" => "image/svg+xml", ".bmp" => "image/bmp",
        ".tif" => "image/tiff", ".tiff" => "image/tiff", ".pdf" => "application/pdf",
        ".txt" => "text/plain", ".md" => "text/markdown", ".csv" => "text/csv", ".html" => "text/html",
        ".json" => "application/json", ".xml" => "application/xml", ".zip" => "application/zip",
        ".gz" => "application/gzip", ".doc" => "application/msword",
        ".docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        ".xls" => "application/vnd.ms-excel",
        ".xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        ".ppt" => "application/vnd.ms-powerpoint",
        ".pptx" => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        ".key" => "application/vnd.apple.keynote", ".pages" => "application/vnd.apple.pages",
        ".numbers" => "application/vnd.apple.numbers", ".mp3" => "audio/mpeg", ".m4a" => "audio/mp4",
        ".wav" => "audio/wav", ".mp4" => "video/mp4", ".mov" => "video/quicktime", ".webm" => "video/webm"
      }.freeze
      DEFAULT_CONTENT_TYPE = "application/octet-stream"

      # Uploads a file as an attachment: creates a direct upload, then PUTs the
      # bytes to its sgid route.
      #
      # +source+ is one of:
      # * a String — the file's bytes; +filename:+ is required
      # * a Pathname — a file on disk, read as it is sent; +filename+ defaults
      #   to its basename and the size is the file's
      # * a File — the same, from its current position
      # * another IO (anything that responds to +read+) — +filename:+ and
      #   +byte_size:+ are both required
      # * a {Basecamp::RequestBody} — sent as it is; a stream of unknown length
      #   needs +byte_size:+
      #
      # A source whose length is unknown is refused as a usage error before any
      # request: the create declares the byte size. An empty filename is too.
      #
      # The PUT carries Content-MD5 (RFC 1864), hashed from the source before
      # the create, so a source that cannot be read fails before anything is
      # staged. bc3 answers a repeat PUT 204 only when its Content-MD5 names
      # the file it stored, so the header is what makes a resend safe. A source
      # the SDK can read twice is hashed: a String, a file, a RequestBody's
      # stream factory (opened once more to hash it), or an IO that can seek
      # (hashed, then sought back to where it stood). An IO that cannot seek (a
      # pipe, a socket, $stdin) is sent without the header rather than buffered
      # to hash it; a resend of it can then be refused (403).
      #
      # The PUT is sent once; a 429, 503 or network failure is raised, not
      # retried. The error the PUT raises keeps its class and carries a
      # {Basecamp::PendingUpload} as +pending_upload+: to resend, call
      # +upload_direct_upload+ with its +attachable_sgid+, its +content_type+,
      # the same bytes, and +request_options: pending.request_options(yours)+,
      # which adds the Content-MD5 (SPEC §18).
      #
      # A caller of the generated +upload_direct_upload+ alone gets no hash:
      # it sends Content-MD5 only when the request options' headers carry it.
      #
      # @param source [String, Pathname, IO, Basecamp::RequestBody]
      # @param filename [String, nil] the attachment's name
      # @param content_type [String, nil] defaults to a RequestBody source's own
      #   content type, then the type the filename's extension names, else
      #   application/octet-stream
      # @param byte_size [Integer, nil] the source's exact length, for a stream
      # @param on_progress [#call, nil] called with (sent, total) as the bytes
      #   are sent, and at least once on completion (an empty upload reports
      #   (0, 0)); defaults to a RequestBody source's own callback
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13):
      #   the create gets them as given, the PUT a copy carrying Content-MD5 in
      #   place of any of the caller's (never the caller's object, which is not
      #   changed)
      # @return [Basecamp::UploadedAttachment]
      # @raise [Basecamp::UsageError] on a source it cannot size or name
      def upload(source, filename: nil, content_type: nil, byte_size: nil, on_progress: nil, request_options: nil)
        raise UsageError.new("upload on_progress must respond to #call") \
          unless on_progress.nil? || on_progress.respond_to?(:call)

        body, default_filename = upload_body(source, byte_size)
        name = filename.nil? || filename.to_s.empty? ? default_filename : filename.to_s
        raise UsageError.new("upload needs a filename for bytes or a stream") if name.nil? || name.empty?

        type = [ content_type, body.content_type ].map(&:to_s).find { |t| !t.empty? } || content_type_for(name)
        callback = on_progress || body.on_progress
        size = body.length
        RequestOptions.check!(request_options)
        # Hashed before the create, once per upload; the pass reports no progress.
        content_md5 = content_md5_of(body)

        created = with_upload_hint(STORAGE_LIMIT_HINT => [ 507 ]) do
          create_direct_upload(
            blob: { filename: name, byte_size: size, content_type: type },
            request_options: request_options
          )
        end

        # The answer is not decoded, so an array, a string or null reaches here as is.
        raise ApiError.new("CreateDirectUpload answered without a direct upload object") unless created.is_a?(Hash)

        sgid = created["attachable_sgid"]
        raise ApiError.new("CreateDirectUpload answered no attachable_sgid") unless sgid.is_a?(String) && !sgid.empty?

        # -1, not 0, so an empty upload still reports (0, 0) below.
        reported = -1
        progress = callback && lambda { |sent, total|
          reported = sent
          callback.call(sent, total)
        }

        pending = PendingUpload.new(attachable_sgid: sgid, content_type: type, content_md5: content_md5)
        begin
          with_upload_hint(UPLOAD_GONE_HINT => [ 404 ], UPLOAD_REFUSED_HINT => [ 403 ]) do
            upload_direct_upload(
              attachable_sgid: sgid,
              data: body.with_length_and_progress(size, progress),
              content_type: type,
              request_options: pending.request_options(request_options)
            )
          end
        rescue Basecamp::Error => e
          # The error keeps its class, so rescue-by-class still works; it gains
          # what a resend needs.
          e.instance_variable_set(:@pending_upload, pending)
          raise
        end
        # A transport that streamed without reporting (an empty body, or an app
        # executor that read it whole) still tells the caller it finished.
        callback.call(size, size) if callback && reported < size

        UploadedAttachment.new(
          attachable_sgid: sgid,
          filename: created["filename"] || name,
          content_type: created["content_type"] || type,
          byte_size: created["byte_size"] || size,
          previewable: created["previewable"],
          preview_status_url: created["preview_status_url"]
        )
      end

      private

      # The source as a RequestBody of known length, and the filename it
      # implies (nil when it implies none).
      def upload_body(source, byte_size)
        raise UsageError.new("upload byte_size must be a non-negative Integer") \
          unless byte_size.nil? || (byte_size.is_a?(Integer) && byte_size >= 0)

        body, default_filename = \
          case source
          when RequestBody
            [ source, source.path && File.basename(source.path) ]
          when String
            [ RequestBody.bytes(source), nil ]
          when Pathname
            [ RequestBody.file(source), source.basename.to_s ]
          when File
            [ RequestBody.coerce(source), File.basename(source.path) ]
          else
            raise UsageError.new("upload source must be a String, a Pathname, an IO or a Basecamp::RequestBody") \
              unless source.respond_to?(:read)

            # A bare stream's own size is not trusted: only the caller can say
            # how many bytes it will yield.
            [ RequestBody.coerce(source).with_length_and_progress(nil, nil), nil ]
          end

        # A size the composite measured wins over none, and a byte_size that
        # disagrees with it would declare one size to the create and send another.
        raise UsageError.new("upload byte_size #{byte_size} disagrees with the source's #{body.length} bytes",
          hint: "Omit byte_size: for a String, a file or a sized RequestBody.") \
          if byte_size && body.length && byte_size != body.length

        length = byte_size || body.length
        raise UsageError.new("upload needs byte_size for a stream of unknown length",
          hint: "Pass byte_size: with the stream's exact length in bytes.") if length.nil?

        [ body.with_length_and_progress(length, body.on_progress), default_filename ]
      end

      # The body's Content-MD5, or nil for one the SDK can read only once. The
      # hash reads the source itself, never through the progress reader.
      def content_md5_of(body)
        if body.bytes?
          Digest::MD5.base64digest(body.data)
        elsif body.rereadable?
          io = body.open
          begin
            AttachmentsExtensions.content_md5(io)
          ensure
            io.close if body.close_after_send? && io.respond_to?(:close)
          end
        end
      end

      def content_type_for(filename)
        CONTENT_TYPES.fetch(File.extname(filename).downcase, DEFAULT_CONTENT_TYPE)
      end

      # Runs the block, giving an error of a listed status the hint when the
      # response carried none. The error keeps its class, code and status; a
      # 403's class-default hint counts as none.
      def with_upload_hint(hints)
        yield
      rescue Basecamp::Error => e
        hint = hints.find { |_, statuses| statuses.include?(e.http_status) }&.first
        e.instance_variable_set(:@hint, hint) if hint && unhinted?(e)
        raise
      end

      def unhinted?(error)
        error.hint.nil? || error.hint.to_s.empty? || \
          (error.is_a?(ForbiddenError) && error.hint == ForbiddenError::DEFAULT_HINT)
      end
    end
  end
end
