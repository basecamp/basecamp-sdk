# frozen_string_literal: true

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
      UPLOAD_GONE_HINT = "This direct upload no longer exists: one unused for 30 days is deleted. Start a new upload."
      UPLOAD_REFUSED_HINT = "This direct upload already holds a different file, or you can't upload to it. " \
        "Start a new upload."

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
      # request: the create declares the byte size.
      #
      # The PUT is sent once; a 429, 503 or network failure is raised, not
      # retried. To resend, call +upload_direct_upload+ with the same sgid and
      # the same bytes: the server answers a repeat of the stored bytes with
      # 204 and stores nothing (SPEC §18).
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
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13),
      #   passed to both requests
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

        created = with_upload_hint(STORAGE_LIMIT_HINT => [ 507 ]) do
          create_direct_upload(
            blob: { filename: name, byte_size: size, content_type: type },
            request_options: request_options
          )
        end

        sgid = created["attachable_sgid"]
        raise ApiError.new("CreateDirectUpload answered no attachable_sgid") unless sgid.is_a?(String) && !sgid.empty?

        # -1, not 0, so an empty upload still reports (0, 0) below.
        reported = -1
        progress = callback && lambda { |sent, total|
          reported = sent
          callback.call(sent, total)
        }

        with_upload_hint(UPLOAD_GONE_HINT => [ 404 ], UPLOAD_REFUSED_HINT => [ 403 ]) do
          upload_direct_upload(
            attachable_sgid: sgid,
            data: body.with_length_and_progress(size, progress),
            content_type: type,
            request_options: request_options
          )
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
