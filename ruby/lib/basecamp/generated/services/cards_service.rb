# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Cards operations
    #
    # @generated from OpenAPI spec
    class CardsService < BaseService

      # Get a card by ID
      # @param card_id [Integer] card id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(card_id:, request_options: nil)
        with_operation(service: "cards", operation: "get", is_mutation: false, resource_id: card_id) do
          http_get("/card_tables/cards/#{card_id}.json", operation: "GetCard", request_options: request_options).json(operation: "GetCard")
        end
      end

      # Update an existing card
      # @param card_id [Integer] card id ID
      # @param title [String, nil] title
      # @param content [String, nil] content
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param assignee_ids [Array, nil] assignee ids
      # @param notify [Boolean, nil] Notify people newly assigned through assignee_ids in this same request.
      #   Off unless true, and has no effect without assignee_ids: people already
      #   assigned are not notified again.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_verbatim(card_id:, title: nil, content: nil, due_on: nil, assignee_ids: nil, notify: nil, request_options: nil)
        with_operation(service: "cards", operation: "update_verbatim", is_mutation: true, resource_id: card_id) do
          http_put("/card_tables/cards/#{card_id}.json", body: compact_params(title: title, content: content, due_on: due_on, assignee_ids: assignee_ids, notify: notify), operation: "UpdateCard", request_options: request_options).json(operation: "UpdateCard")
        end
      end

      # Assign a card to one person, replacing its assignees and notifying the new one.
      # @param card_id [Integer] card id ID
      # @param assignee_id [String] The id of the person to assign, as a string, or `me` for the current
      #   person. Replaces everyone assigned to the card now.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def assign(card_id:, assignee_id:, request_options: nil)
        with_operation(service: "cards", operation: "assign", is_mutation: true, resource_id: card_id) do
          http_post("/card_tables/cards/#{card_id}/assignments.json", body: compact_params(assignee_id: assignee_id), operation: "AssignCard", request_options: request_options).json(operation: "AssignCard")
        end
      end

      # Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).
      # @param card_id [Integer] card id ID
      # @param column_id [Integer] Any column in the card's project, on this or another card table, or a
      #   wormhole id to send the card to another project.
      # @param position [Integer, nil] 1-indexed position within the destination column. Defaults to 1 (top).
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def move(card_id:, column_id:, position: nil, request_options: nil)
        with_operation(service: "cards", operation: "move", is_mutation: true, resource_id: card_id) do
          http_post("/card_tables/cards/#{card_id}/moves.json", body: compact_params(column_id: column_id, position: position), request_options: request_options, operation: "MoveCard")
          nil
        end
      end

      # List cards in a column
      # @param column_id [Integer] column id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(column_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "cards", operation: "list", is_mutation: false, resource_id: column_id) do
          params = compact_query_params(page: page)
          paginate("/card_tables/lists/#{column_id}/cards.json", params: params, operation: "ListCards", max_items: max_items, request_options: request_options)
        end
      end

      # List cards in a column
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param column_id [Integer] column id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(column_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "cards", operation: "list", is_mutation: false, resource_id: column_id) do
          params = compact_query_params(page: page)
          read_page("/card_tables/lists/#{column_id}/cards.json", params: params, operation: "ListCards", continuation: continuation, request_options: request_options)
        end
      end

      # Create a card in a column
      # @param column_id [Integer] column id ID
      # @param title [String] title
      # @param content [String, nil] content
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param assignee_ids [Array, nil] People to assign to the new card. BC3 keeps only the ids it finds among
      #   the card table's reachable people and silently drops the rest.
      # @param notify [Boolean, nil] Notify the people assigned through assignee_ids. Off unless true.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(column_id:, title:, content: nil, due_on: nil, assignee_ids: nil, notify: nil, request_options: nil)
        with_operation(service: "cards", operation: "create", is_mutation: true, resource_id: column_id) do
          http_post("/card_tables/lists/#{column_id}/cards.json", body: compact_params(title: title, content: content, due_on: due_on, assignee_ids: assignee_ids, notify: notify), operation: "CreateCard", request_options: request_options).json(operation: "CreateCard")
        end
      end
    end
  end
end
