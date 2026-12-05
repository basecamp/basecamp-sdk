# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Forwards operations
    #
    # @generated from OpenAPI spec
    class ForwardsService < BaseService

      # Get a forward by ID
      # @param forward_id [Integer] forward id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(forward_id:, request_options: nil)
        with_operation(service: "forwards", operation: "get", is_mutation: false, resource_id: forward_id) do
          http_get("/inbox_forwards/#{forward_id}.json", operation: "GetForward", request_options: request_options).json(operation: "GetForward")
        end
      end

      # List all replies to a forward
      # @param forward_id [Integer] forward id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_replies(forward_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "forwards", operation: "list_replies", is_mutation: false, resource_id: forward_id) do
          params = compact_query_params(page: page)
          paginate("/inbox_forwards/#{forward_id}/replies.json", params: params, operation: "ListForwardReplies", max_items: max_items, request_options: request_options)
        end
      end

      # List all replies to a forward
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param forward_id [Integer] forward id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_replies_page(forward_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "forwards", operation: "list_replies", is_mutation: false, resource_id: forward_id) do
          params = compact_query_params(page: page)
          read_page("/inbox_forwards/#{forward_id}/replies.json", params: params, operation: "ListForwardReplies", continuation: continuation, request_options: request_options)
        end
      end

      # Get a forward reply by ID
      # @param forward_id [Integer] forward id ID
      # @param reply_id [Integer] reply id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_reply(forward_id:, reply_id:, request_options: nil)
        with_operation(service: "forwards", operation: "get_reply", is_mutation: false, resource_id: reply_id) do
          http_get("/inbox_forwards/#{forward_id}/replies/#{reply_id}.json", operation: "GetForwardReply", request_options: request_options).json(operation: "GetForwardReply")
        end
      end

      # Get an inbox by ID
      # @param inbox_id [Integer] inbox id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_inbox(inbox_id:, request_options: nil)
        with_operation(service: "forwards", operation: "get_inbox", is_mutation: false, resource_id: inbox_id) do
          http_get("/inboxes/#{inbox_id}.json", operation: "GetInbox", request_options: request_options).json(operation: "GetInbox")
        end
      end

      # List all forwards in an inbox
      # @param inbox_id [Integer] inbox id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(inbox_id:, sort: nil, direction: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "forwards", operation: "list", is_mutation: false, resource_id: inbox_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          paginate("/inboxes/#{inbox_id}/inbox_forwards.json", params: params, operation: "ListForwards", max_items: max_items, request_options: request_options)
        end
      end

      # List all forwards in an inbox
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param inbox_id [Integer] inbox id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(inbox_id:, sort: nil, direction: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "forwards", operation: "list", is_mutation: false, resource_id: inbox_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          read_page("/inboxes/#{inbox_id}/inbox_forwards.json", params: params, operation: "ListForwards", continuation: continuation, request_options: request_options)
        end
      end
    end
  end
end
