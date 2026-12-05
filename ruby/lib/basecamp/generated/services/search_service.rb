# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Search operations
    #
    # @generated from OpenAPI spec
    class SearchService < BaseService

      # Search for content across the account
      # @param q [String] q
      # @param type_names [Array, nil] Recording types to include. Use `key` values from the metadata
      #   endpoint's `recording_search_types`. Available since Basecamp 5.
      # @param bucket_ids [Array, nil] Project IDs to filter by. Available since Basecamp 5.
      # @param creator_ids [Array, nil] Creator person IDs to filter by. Available since Basecamp 5.
      # @param file_type [String, nil] Filter attachments by type. Use `key` values from the metadata
      #   endpoint's `file_search_types`.
      # @param exclude_chat [Boolean, nil] Set to true to exclude chat results.
      # @param since [String, nil] last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
      # @param from [String, nil] With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC,
      #   included in full). The `since` presets match when a recording was last
      #   updated; `custom` matches when it was created, between `from` and
      #   `to`. If `from` or `to` is missing or unreadable, the search covers
      #   all time (BC3 #14236).
      # @param to [String, nil] With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC,
      #   included in full). Reversed dates are swapped, and dates after today
      #   are treated as today.
      # @param sort [String, nil] best_match|recency
      # @param type [String, nil] Deprecated: prefer type_names[].
      # @param bucket_id [Integer, nil] Deprecated: prefer bucket_ids[].
      # @param creator_id [Integer, nil] Deprecated: prefer creator_ids[].
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def search(q:, type_names: nil, bucket_ids: nil, creator_ids: nil, file_type: nil, exclude_chat: nil, since: nil, from: nil, to: nil, sort: nil, type: nil, bucket_id: nil, creator_id: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "search", operation: "search", is_mutation: false) do
          params = compact_query_params(q: q, type_names: type_names, bucket_ids: bucket_ids, creator_ids: creator_ids, file_type: file_type, exclude_chat: exclude_chat, since: since, from: from, to: to, sort: sort, type: type, bucket_id: bucket_id, creator_id: creator_id, page: page)
          paginate("/search.json", params: params, operation: "Search", max_items: max_items, request_options: request_options)
        end
      end

      # Search for content across the account
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # q may be nil when a continuation is given: it carries the query.
      # @param q [String, nil] q
      # @param type_names [Array, nil] Recording types to include. Use `key` values from the metadata
      #   endpoint's `recording_search_types`. Available since Basecamp 5.
      # @param bucket_ids [Array, nil] Project IDs to filter by. Available since Basecamp 5.
      # @param creator_ids [Array, nil] Creator person IDs to filter by. Available since Basecamp 5.
      # @param file_type [String, nil] Filter attachments by type. Use `key` values from the metadata
      #   endpoint's `file_search_types`.
      # @param exclude_chat [Boolean, nil] Set to true to exclude chat results.
      # @param since [String, nil] last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
      # @param from [String, nil] With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC,
      #   included in full). The `since` presets match when a recording was last
      #   updated; `custom` matches when it was created, between `from` and
      #   `to`. If `from` or `to` is missing or unreadable, the search covers
      #   all time (BC3 #14236).
      # @param to [String, nil] With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC,
      #   included in full). Reversed dates are swapped, and dates after today
      #   are treated as today.
      # @param sort [String, nil] best_match|recency
      # @param type [String, nil] Deprecated: prefer type_names[].
      # @param bucket_id [Integer, nil] Deprecated: prefer bucket_ids[].
      # @param creator_id [Integer, nil] Deprecated: prefer creator_ids[].
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def search_page(q: nil, type_names: nil, bucket_ids: nil, creator_ids: nil, file_type: nil, exclude_chat: nil, since: nil, from: nil, to: nil, sort: nil, type: nil, bucket_id: nil, creator_id: nil, page: nil, continuation: nil, request_options: nil)
        if q.nil? && continuation.to_s.empty?
          raise Basecamp::UsageError.new("q is required unless a continuation is given")
        end
        with_operation(service: "search", operation: "search", is_mutation: false) do
          params = compact_query_params(q: q, type_names: type_names, bucket_ids: bucket_ids, creator_ids: creator_ids, file_type: file_type, exclude_chat: exclude_chat, since: since, from: from, to: to, sort: sort, type: type, bucket_id: bucket_id, creator_id: creator_id, page: page)
          read_page("/search.json", params: params, operation: "Search", continuation: continuation, request_options: request_options)
        end
      end

      # Get search metadata (available filter options)
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def metadata(request_options: nil)
        with_operation(service: "search", operation: "metadata", is_mutation: false) do
          http_get("/searches/metadata.json", operation: "GetSearchMetadata", request_options: request_options).json(operation: "GetSearchMetadata")
        end
      end
    end
  end
end
