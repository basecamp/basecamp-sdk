# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Gauges operations
    #
    # @generated from OpenAPI spec
    class GaugesService < BaseService

      # Get a gauge needle by ID
      # @param needle_id [Integer] needle id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_gauge_needle(needle_id:, request_options: nil)
        with_operation(service: "gauges", operation: "get_gauge_needle", is_mutation: false, resource_id: needle_id) do
          http_get("/gauge_needles/#{needle_id}.json", operation: "GetGaugeNeedle", request_options: request_options).json(operation: "GetGaugeNeedle")
        end
      end

      # Update a gauge needle's description. Position and color are immutable.
      # @param needle_id [Integer] needle id ID
      # @param gauge_needle [Hash] gauge needle
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_gauge_needle(needle_id:, gauge_needle:, request_options: nil)
        with_operation(service: "gauges", operation: "update_gauge_needle", is_mutation: true, resource_id: needle_id) do
          http_put("/gauge_needles/#{needle_id}.json", body: compact_params(gauge_needle: gauge_needle), operation: "UpdateGaugeNeedle", request_options: request_options).json(operation: "UpdateGaugeNeedle")
        end
      end

      # Destroy a gauge needle
      # @param needle_id [Integer] needle id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def destroy_gauge_needle(needle_id:, request_options: nil)
        with_operation(service: "gauges", operation: "destroy_gauge_needle", is_mutation: true, resource_id: needle_id) do
          http_delete("/gauge_needles/#{needle_id}.json", request_options: request_options, operation: "DestroyGaugeNeedle")
          nil
        end
      end

      # Enable or disable the gauge for a project. Only project admins can toggle gauges.
      # @param project_id [Integer] project id ID
      # @param gauge [Hash] gauge
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def toggle_gauge(project_id:, gauge:, request_options: nil)
        with_operation(service: "gauges", operation: "toggle_gauge", is_mutation: true, project_id: project_id) do
          http_put("/projects/#{project_id}/gauge.json", body: compact_params(gauge: gauge), request_options: request_options, operation: "ToggleGauge")
          nil
        end
      end

      # List gauge needles for a project, ordered newest first.
      # @param project_id [Integer] project id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_gauge_needles(project_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "gauges", operation: "list_gauge_needles", is_mutation: false, project_id: project_id) do
          params = compact_query_params(page: page)
          paginate("/projects/#{project_id}/gauge/needles.json", params: params, operation: "ListGaugeNeedles", max_items: max_items, request_options: request_options)
        end
      end

      # List gauge needles for a project, ordered newest first.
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
      def list_gauge_needles_page(project_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "gauges", operation: "list_gauge_needles", is_mutation: false, project_id: project_id) do
          params = compact_query_params(page: page)
          read_page("/projects/#{project_id}/gauge/needles.json", params: params, operation: "ListGaugeNeedles", continuation: continuation, request_options: request_options)
        end
      end

      # Create a gauge needle (progress update) for a project
      # @param project_id [Integer] project id ID
      # @param gauge_needle [Hash] gauge needle
      # @param notify [String, nil] Who to notify: "everyone", "default" (the project's existing
      #   subscribers), or "custom" (the people in `subscriptions`). Omit for
      #   nobody: bc3 defaults `notify` to "custom", which with no `subscriptions`
      #   notifies no one, and any unrecognized value (`Subscribers#find_subscribers`
      #   accepts exactly these three) falls through to nobody as well.
      # @param subscriptions [Array, nil] Array of people IDs to notify (only used when notify is "custom")
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_gauge_needle(project_id:, gauge_needle:, notify: nil, subscriptions: nil, request_options: nil)
        with_operation(service: "gauges", operation: "create_gauge_needle", is_mutation: true, project_id: project_id) do
          http_post("/projects/#{project_id}/gauge/needles.json", body: compact_params(gauge_needle: gauge_needle, notify: notify, subscriptions: subscriptions), operation: "CreateGaugeNeedle", request_options: request_options).json(operation: "CreateGaugeNeedle")
        end
      end

      # List gauges across all projects the authenticated user has access to.
      # @param bucket_ids [String, nil] Comma-separated list of project IDs. When provided, results are returned
      #   in the order specified instead of by risk level.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_gauges(bucket_ids: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "gauges", operation: "list_gauges", is_mutation: false) do
          params = compact_query_params(bucket_ids: bucket_ids, page: page)
          paginate("/reports/gauges.json", params: params, operation: "ListGauges", max_items: max_items, request_options: request_options)
        end
      end

      # List gauges across all projects the authenticated user has access to.
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param bucket_ids [String, nil] Comma-separated list of project IDs. When provided, results are returned
      #   in the order specified instead of by risk level.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_gauges_page(bucket_ids: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "gauges", operation: "list_gauges", is_mutation: false) do
          params = compact_query_params(bucket_ids: bucket_ids, page: page)
          read_page("/reports/gauges.json", params: params, operation: "ListGauges", continuation: continuation, request_options: request_options)
        end
      end
    end
  end
end
