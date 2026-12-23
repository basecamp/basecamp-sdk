# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Messages operations
    #
    # @generated from OpenAPI spec
    class MessagesService < BaseService

      # List messages on a message board
      # @param board_id [Integer] board id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(board_id:, sort: nil, direction: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "messages", operation: "list", is_mutation: false, resource_id: board_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          paginate("/message_boards/#{board_id}/messages.json", params: params, operation: "ListMessages", max_items: max_items, request_options: request_options)
        end
      end

      # List messages on a message board
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param board_id [Integer] board id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(board_id:, sort: nil, direction: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "messages", operation: "list", is_mutation: false, resource_id: board_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          read_page("/message_boards/#{board_id}/messages.json", params: params, operation: "ListMessages", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new message on a message board
      # @param board_id [Integer] board id ID
      # @param subject [String] subject
      # @param content [String, nil] content
      # @param status [String, nil] active|drafted
      # @param category_id [Integer, nil] category id
      # @param subscriptions [Array, nil] subscriptions
      # @param visible_to_clients [Boolean, nil] visible to clients
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(board_id:, subject:, content: nil, status: nil, category_id: nil, subscriptions: nil, visible_to_clients: nil, request_options: nil)
        with_operation(service: "messages", operation: "create", is_mutation: true, resource_id: board_id) do
          http_post("/message_boards/#{board_id}/messages.json", body: compact_params(subject: subject, content: content, status: status, category_id: category_id, subscriptions: subscriptions, visible_to_clients: visible_to_clients), operation: "CreateMessage", request_options: request_options).json(operation: "CreateMessage")
        end
      end

      # Get a single message by id
      # @param message_id [Integer] message id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(message_id:, request_options: nil)
        with_operation(service: "messages", operation: "get", is_mutation: false, resource_id: message_id) do
          http_get("/messages/#{message_id}.json", operation: "GetMessage", request_options: request_options).json(operation: "GetMessage")
        end
      end

      # Update an existing message
      # @param message_id [Integer] message id ID
      # @param subject [String, nil] subject
      # @param content [String, nil] content
      # @param status [String, nil] active|drafted
      # @param category_id [Integer, String, nil] category id.
      #   Unset (nil) leaves it unchanged, an id sets it, and "" removes it.
      # @param content_version [String, nil] The `content_version` of the read this update is based on. When the
      #   message's subject or content has been edited since, Basecamp answers 409
      #   (ContentVersionConflictError) and saves nothing. Send the version you read,
      #   never one fetched just to send: a fresh version always matches, and the
      #   update then erases the edit it should have stopped at. Omitted, the update
      #   goes through unchecked.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(message_id:, subject: nil, content: nil, status: nil, category_id: nil, content_version: nil, request_options: nil)
        with_operation(service: "messages", operation: "update", is_mutation: true, resource_id: message_id) do
          http_put("/messages/#{message_id}.json", body: compact_params(subject: subject, content: content, status: status, category_id: category_id, content_version: content_version), operation: "UpdateMessage", request_options: request_options).json(operation: "UpdateMessage")
        end
      end

      # Pin a message to the top of the message board
      # @param message_id [Integer] message id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def pin(message_id:, request_options: nil)
        with_operation(service: "messages", operation: "pin", is_mutation: true, resource_id: message_id) do
          http_post("/recordings/#{message_id}/pin.json", request_options: request_options, operation: "PinMessage")
          nil
        end
      end

      # Unpin a message from the message board
      # @param message_id [Integer] message id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def unpin(message_id:, request_options: nil)
        with_operation(service: "messages", operation: "unpin", is_mutation: true, resource_id: message_id) do
          http_delete("/recordings/#{message_id}/pin.json", request_options: request_options, operation: "UnpinMessage")
          nil
        end
      end
    end
  end
end
