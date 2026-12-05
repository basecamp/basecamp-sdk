# frozen_string_literal: true

module Basecamp
  module Services
    # Service for CardColumns operations
    #
    # @generated from OpenAPI spec
    class CardColumnsService < BaseService

      # Set the color of a column
      # @param bucket_id [Integer] bucket id ID
      # @param column_id [Integer] column id ID
      # @param color [String] Valid colors: white, red, orange, yellow, green, blue, aqua, purple, gray, pink, brown
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def set_color(bucket_id:, column_id:, color:, request_options: nil)
        with_operation(service: "cardcolumns", operation: "set_color", is_mutation: true, project_id: bucket_id, resource_id: column_id) do
          http_put("/buckets/#{bucket_id}/card_tables/columns/#{column_id}/color.json", body: compact_params(color: color), operation: "SetCardColumnColor", request_options: request_options).json(operation: "SetCardColumnColor")
        end
      end

      # Enable on-hold section in a column
      # @param bucket_id [Integer] bucket id ID
      # @param column_id [Integer] column id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def enable_on_hold(bucket_id:, column_id:, request_options: nil)
        with_operation(service: "cardcolumns", operation: "enable_on_hold", is_mutation: true, project_id: bucket_id, resource_id: column_id) do
          http_post("/buckets/#{bucket_id}/card_tables/columns/#{column_id}/on_hold.json", operation: "EnableCardColumnOnHold", request_options: request_options).json(operation: "EnableCardColumnOnHold")
        end
      end

      # Disable on-hold section in a column
      # @param bucket_id [Integer] bucket id ID
      # @param column_id [Integer] column id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def disable_on_hold(bucket_id:, column_id:, request_options: nil)
        with_operation(service: "cardcolumns", operation: "disable_on_hold", is_mutation: true, project_id: bucket_id, resource_id: column_id) do
          http_delete("/buckets/#{bucket_id}/card_tables/columns/#{column_id}/on_hold.json", operation: "DisableCardColumnOnHold", request_options: request_options).json(operation: "DisableCardColumnOnHold")
        end
      end

      # Get a card column by ID
      # @param column_id [Integer] column id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(column_id:, request_options: nil)
        with_operation(service: "cardcolumns", operation: "get", is_mutation: false, resource_id: column_id) do
          http_get("/card_tables/columns/#{column_id}.json", operation: "GetCardColumn", request_options: request_options).json(operation: "GetCardColumn")
        end
      end

      # Update an existing column
      # @param column_id [Integer] column id ID
      # @param title [String, nil] title
      # @param description [String, nil] description
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(column_id:, title: nil, description: nil, request_options: nil)
        with_operation(service: "cardcolumns", operation: "update", is_mutation: true, resource_id: column_id) do
          http_put("/card_tables/columns/#{column_id}.json", body: compact_params(title: title, description: description), operation: "UpdateCardColumn", request_options: request_options).json(operation: "UpdateCardColumn")
        end
      end

      # Subscribe to a card column (watch for changes)
      # @param column_id [Integer] column id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def subscribe_to_column(column_id:, request_options: nil)
        with_operation(service: "cardcolumns", operation: "subscribe_to_column", is_mutation: true, resource_id: column_id) do
          http_post("/card_tables/lists/#{column_id}/subscription.json", request_options: request_options, operation: "SubscribeToCardColumn")
          nil
        end
      end

      # Unsubscribe from a card column (stop watching for changes)
      # @param column_id [Integer] column id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def unsubscribe_from_column(column_id:, request_options: nil)
        with_operation(service: "cardcolumns", operation: "unsubscribe_from_column", is_mutation: true, resource_id: column_id) do
          http_delete("/card_tables/lists/#{column_id}/subscription.json", request_options: request_options, operation: "UnsubscribeFromCardColumn")
          nil
        end
      end

      # Create a column in a card table
      # @param card_table_id [Integer] card table id ID
      # @param title [String] title
      # @param description [String, nil] description
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(card_table_id:, title:, description: nil, request_options: nil)
        with_operation(service: "cardcolumns", operation: "create", is_mutation: true, resource_id: card_table_id) do
          http_post("/card_tables/#{card_table_id}/columns.json", body: compact_params(title: title, description: description), operation: "CreateCardColumn", request_options: request_options).json(operation: "CreateCardColumn")
        end
      end

      # Move a column to a slot within its card table. target_id is the card table's own id (the same as cardTableId), not a column; position is the 1-based slot among the columns, not counting Triage, Not Now or Done.
      # @param card_table_id [Integer] card table id ID
      # @param source_id [Integer] The column to move.
      # @param target_id [Integer] The card table the column moves within: the same id as `cardTableId`.
      #   Basecamp refuses any other destination, a column included, with 422.
      # @param position [Integer, nil] 1-based slot among the card table's columns, not counting Triage,
      #   Not Now or Done. 1 puts the column first; a slot past the last puts it
      #   last. Default: 1.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def move(card_table_id:, source_id:, target_id:, position: nil, request_options: nil)
        with_operation(service: "cardcolumns", operation: "move", is_mutation: true, resource_id: card_table_id) do
          http_post("/card_tables/#{card_table_id}/moves.json", body: compact_params(source_id: source_id, target_id: target_id, position: position), request_options: request_options, operation: "MoveCardColumn")
          nil
        end
      end
    end
  end
end
