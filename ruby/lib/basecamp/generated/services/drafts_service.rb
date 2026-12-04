# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Drafts operations
    #
    # @generated from OpenAPI spec
    class DraftsService < BaseService

      # List the current user's drafts across their active projects, most recently
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_my_drafts(page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "drafts", operation: "list_my_drafts", is_mutation: false) do
          params = compact_query_params(page: page)
          paginate("/my/drafts.json", params: params, operation: "ListMyDrafts", max_items: max_items, request_options: request_options)
        end
      end

      # List the current user's drafts across their active projects, most recently
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_my_drafts_page(page: nil, continuation: nil, request_options: nil)
        with_operation(service: "drafts", operation: "list_my_drafts", is_mutation: false) do
          params = compact_query_params(page: page)
          read_page("/my/drafts.json", params: params, operation: "ListMyDrafts", continuation: continuation, request_options: request_options)
        end
      end
    end
  end
end
