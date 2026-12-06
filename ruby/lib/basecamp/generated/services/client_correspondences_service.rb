# frozen_string_literal: true

module Basecamp
  module Services
    # Service for ClientCorrespondences operations
    #
    # @generated from OpenAPI spec
    class ClientCorrespondencesService < BaseService

      # List all client correspondences in a project
      # @param bucket_id [Integer] bucket id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(bucket_id:, sort: nil, direction: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "clientcorrespondences", operation: "list", is_mutation: false, project_id: bucket_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          paginate("/buckets/#{bucket_id}/client/correspondences.json", params: params, operation: "ListClientCorrespondences", max_items: max_items, request_options: request_options)
        end
      end

      # List all client correspondences in a project
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param bucket_id [Integer] bucket id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(bucket_id:, sort: nil, direction: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "clientcorrespondences", operation: "list", is_mutation: false, project_id: bucket_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          read_page("/buckets/#{bucket_id}/client/correspondences.json", params: params, operation: "ListClientCorrespondences", continuation: continuation, request_options: request_options)
        end
      end

      # Get a single client correspondence by id
      # @param correspondence_id [Integer] correspondence id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(correspondence_id:, request_options: nil)
        with_operation(service: "clientcorrespondences", operation: "get", is_mutation: false, resource_id: correspondence_id) do
          http_get("/client/correspondences/#{correspondence_id}.json", operation: "GetClientCorrespondence", request_options: request_options).json(operation: "GetClientCorrespondence")
        end
      end
    end
  end
end
