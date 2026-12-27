# frozen_string_literal: true

require "uri"

module Basecamp
  module Services
    # Service for Attachments operations
    #
    # @generated from OpenAPI spec
    class AttachmentsService < BaseService

      # Create an attachment (upload a file for embedding).
      # @param data [String, IO, Basecamp::RequestBody] Binary file data to upload: bytes, an IO, or a
      #   RequestBody (a file or a stream factory, with optional length and on_progress) so a large
      #   upload is never held in memory
      # @param content_type [String] MIME type of the file (e.g., "application/pdf", "image/png")
      # @param name [String] name
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(data:, content_type:, name:, request_options: nil)
        with_operation(service: "attachments", operation: "create", is_mutation: true) do
          http_post_raw("/attachments.json?#{URI.encode_www_form(compact_query_params(name: name))}", body: data, content_type: content_type, operation: "CreateAttachment", request_options: request_options).json(operation: "CreateAttachment")
        end
      end

      # Create a direct upload: an attachment awaiting its file, with where to send it.
      # @param blob [Hash] The file a direct upload will receive.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_direct_upload(blob:, request_options: nil)
        with_operation(service: "attachments", operation: "create_direct_upload", is_mutation: true) do
          http_post("/attachments/direct_uploads.json", body: compact_params(blob: blob), operation: "CreateDirectUpload", request_options: request_options).json(operation: "CreateDirectUpload")
        end
      end

      # Upload a direct upload's file. A direct upload takes its file once. Once it is
      # @param attachable_sgid [String] The attachable_sgid CreateDirectUpload returned.
      # @param data [String, IO, Basecamp::RequestBody] Binary file data to upload: bytes, an IO, or a
      #   RequestBody (a file or a stream factory, with optional length and on_progress) so a large
      #   upload is never held in memory
      # @param content_type [String] MIME type of the file (e.g., "application/pdf", "image/png")
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def upload_direct_upload(attachable_sgid:, data:, content_type:, request_options: nil)
        with_operation(service: "attachments", operation: "upload_direct_upload", is_mutation: true) do
          http_put_raw("/attachments/direct_uploads/#{path_segment(attachable_sgid)}.json", body: data, content_type: content_type, operation: "UploadDirectUpload", request_options: request_options)
          nil
        end
      end
    end
  end
end
