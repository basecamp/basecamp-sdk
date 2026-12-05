# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Timeline operations
    #
    # @generated from OpenAPI spec
    class TimelineService < BaseService

      # Get project timeline
      # @param project_id [Integer] project id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def get_project_timeline(project_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "timeline", operation: "get_project_timeline", is_mutation: false, project_id: project_id) do
          params = compact_query_params(page: page)
          paginate("/projects/#{project_id}/timeline.json", params: params, operation: "GetProjectTimeline", max_items: max_items, request_options: request_options)
        end
      end

      # Get project timeline
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param project_id [Integer] project id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def get_project_timeline_page(project_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "timeline", operation: "get_project_timeline", is_mutation: false, project_id: project_id) do
          params = compact_query_params(page: page)
          read_page("/projects/#{project_id}/timeline.json", params: params, operation: "GetProjectTimeline", continuation: continuation, request_options: request_options)
        end
      end
    end
  end
end
