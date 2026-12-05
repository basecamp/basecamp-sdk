# frozen_string_literal: true

module Basecamp
  module Services
    # Service for CardTables operations
    #
    # @generated from OpenAPI spec
    class CardTablesService < BaseService

      # Get a card table by ID
      # @param card_table_id [Integer] card table id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(card_table_id:, request_options: nil)
        with_operation(service: "cardtables", operation: "get", is_mutation: false, resource_id: card_table_id) do
          http_get("/card_tables/#{card_table_id}.json", operation: "GetCardTable", request_options: request_options).json(operation: "GetCardTable")
        end
      end
    end
  end
end
