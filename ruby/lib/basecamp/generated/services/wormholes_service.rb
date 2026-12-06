# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Wormholes operations
    #
    # @generated from OpenAPI spec
    class WormholesService < BaseService

      # Point a card table's wormhole, its shortcut for sending cards to another card table, at a different destination column
      # @param bucket_id [Integer] bucket id ID
      # @param wormhole_id [Integer] wormhole id ID
      # @param destination_recording_id [Integer] Id of the new destination column (on another accessible card table).
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(bucket_id:, wormhole_id:, destination_recording_id:, request_options: nil)
        with_operation(service: "wormholes", operation: "update", is_mutation: true, project_id: bucket_id, resource_id: wormhole_id) do
          http_put("/buckets/#{bucket_id}/card_tables/wormholes/#{wormhole_id}.json", body: compact_params(destination_recording_id: destination_recording_id), operation: "UpdateWormhole", request_options: request_options).json(operation: "UpdateWormhole")
        end
      end

      # Permanently delete a card table's wormhole, the shortcut that sends cards to another card table.
      # @param bucket_id [Integer] bucket id ID
      # @param wormhole_id [Integer] wormhole id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete(bucket_id:, wormhole_id:, request_options: nil)
        with_operation(service: "wormholes", operation: "delete", is_mutation: true, project_id: bucket_id, resource_id: wormhole_id) do
          http_delete("/buckets/#{bucket_id}/card_tables/wormholes/#{wormhole_id}.json", request_options: request_options, operation: "DeleteWormhole")
          nil
        end
      end

      # Add a wormhole to a card table: a standing shortcut that sends cards to a column on another card table, usually in another project.
      # @param bucket_id [Integer] bucket id ID
      # @param card_table_id [Integer] card table id ID
      # @param destination_recording_id [Integer] Id of the destination column (on another accessible card table) to link to.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(bucket_id:, card_table_id:, destination_recording_id:, request_options: nil)
        with_operation(service: "wormholes", operation: "create", is_mutation: true, project_id: bucket_id, resource_id: card_table_id) do
          http_post("/buckets/#{bucket_id}/card_tables/#{card_table_id}/wormholes.json", body: compact_params(destination_recording_id: destination_recording_id), operation: "CreateWormhole", request_options: request_options).json(operation: "CreateWormhole")
        end
      end
    end
  end
end
