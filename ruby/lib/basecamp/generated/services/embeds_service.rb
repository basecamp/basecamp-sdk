# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Embeds operations
    #
    # @generated from OpenAPI spec
    class EmbedsService < BaseService

      # Create an embed for a URL, or return the one Basecamp already has for it.
      # @param url [String] The URL of the content to embed.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(url:, request_options: nil)
        with_operation(service: "embeds", operation: "create", is_mutation: true) do
          http_post("/embeds.json", body: compact_params(url: url), operation: "CreateEmbed", request_options: request_options).json(operation: "CreateEmbed")
        end
      end

      # Get an embed by its sgid.
      # @param sgid [String] An embed's signed global id, an opaque string.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(sgid:, request_options: nil)
        with_operation(service: "embeds", operation: "get", is_mutation: false) do
          http_get("/embeds/#{path_segment(sgid)}.json", operation: "GetEmbed", request_options: request_options).json(operation: "GetEmbed")
        end
      end
    end
  end
end
