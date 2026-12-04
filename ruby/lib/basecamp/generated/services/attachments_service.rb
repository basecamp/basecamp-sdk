# frozen_string_literal: true

require "uri"

module Basecamp
  module Services
    # Service for Attachments operations
    #
    # @generated from OpenAPI spec
    class AttachmentsService < BaseService

      # Create an attachment (upload a file for embedding)
      # @param data [String, IO, Basecamp::RequestBody] Binary file data to upload: bytes, an IO, or a
      #   RequestBody (a file or a stream factory, with optional length and on_progress) so a large
      #   upload is never held in memory
      # @param content_type [String] MIME type of the file (e.g., "application/pdf", "image/png")
      # @param name [String] name
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(data:, content_type:, name:, request_options: nil)
        with_operation(service: "attachments", operation: "create", is_mutation: true) do
          http_post_raw("/attachments.json?name=#{URI.encode_www_form_component(name.to_s)}", body: data, content_type: content_type, operation: "CreateAttachment", request_options: request_options).json(operation: "CreateAttachment")
        end
      end
    end
  end
end
