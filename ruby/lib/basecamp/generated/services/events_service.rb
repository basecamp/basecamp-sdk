# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Events operations
    #
    # @generated from OpenAPI spec
    class EventsService < BaseService

      # List all events for a recording
      # @param recording_id [Integer] recording id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(recording_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "events", operation: "list", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          paginate("/recordings/#{recording_id}/events.json", params: params, operation: "ListEvents", max_items: max_items, request_options: request_options)
        end
      end

      # List all events for a recording
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param recording_id [Integer] recording id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(recording_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "events", operation: "list", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          read_page("/recordings/#{recording_id}/events.json", params: params, operation: "ListEvents", continuation: continuation, request_options: request_options)
        end
      end
    end
  end
end
