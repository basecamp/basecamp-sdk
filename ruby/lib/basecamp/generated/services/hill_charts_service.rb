# frozen_string_literal: true

module Basecamp
  module Services
    # Service for HillCharts operations
    #
    # @generated from OpenAPI spec
    class HillChartsService < BaseService

      # Get the hill chart for a todoset
      # @param todoset_id [Integer] todoset id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(todoset_id:, request_options: nil)
        with_operation(service: "hillcharts", operation: "get", is_mutation: false, resource_id: todoset_id) do
          http_get("/todosets/#{todoset_id}/hill.json", operation: "GetHillChart", request_options: request_options).json(operation: "GetHillChart")
        end
      end

      # Track or untrack todolists on a hill chart
      # @param todoset_id [Integer] todoset id ID
      # @param tracked [Array, nil] tracked
      # @param untracked [Array, nil] untracked
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_settings(todoset_id:, tracked: nil, untracked: nil, request_options: nil)
        with_operation(service: "hillcharts", operation: "update_settings", is_mutation: true, resource_id: todoset_id) do
          http_put("/todosets/#{todoset_id}/hills/settings.json", body: compact_params(tracked: tracked, untracked: untracked), operation: "UpdateHillChartSettings", request_options: request_options).json(operation: "UpdateHillChartSettings")
        end
      end

      # List the progress updates on a todoset's hill chart, newest first.
      # @param todoset_id [Integer] todoset id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_versions(todoset_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "hillcharts", operation: "list_versions", is_mutation: false, resource_id: todoset_id) do
          params = compact_query_params(page: page)
          paginate("/todosets/#{todoset_id}/hills/versions.json", params: params, operation: "ListHillChartVersions", max_items: max_items, request_options: request_options)
        end
      end

      # List the progress updates on a todoset's hill chart, newest first.
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param todoset_id [Integer] todoset id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_versions_page(todoset_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "hillcharts", operation: "list_versions", is_mutation: false, resource_id: todoset_id) do
          params = compact_query_params(page: page)
          read_page("/todosets/#{todoset_id}/hills/versions.json", params: params, operation: "ListHillChartVersions", continuation: continuation, request_options: request_options)
        end
      end

      # Post a progress update on a todoset's hill chart.
      # @param todoset_id [Integer] todoset id ID
      # @param description [String, nil] A note about the update, as rich text (HTML).
      # @param dots [Array, nil] Todolists to move, each with its ID and new position. Todolists left
      #   out keep their current position.
      # @param subscriptions [Array, nil] People to notify of the update and subscribe to it. If absent, nobody
      #   else is notified.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_version(todoset_id:, description: nil, dots: nil, subscriptions: nil, request_options: nil)
        with_operation(service: "hillcharts", operation: "create_version", is_mutation: true, resource_id: todoset_id) do
          http_post("/todosets/#{todoset_id}/hills/versions.json", body: compact_params(description: description, dots: dots, subscriptions: subscriptions), operation: "CreateHillChartVersion", request_options: request_options).json(operation: "CreateHillChartVersion")
        end
      end

      # Get one progress update from a todoset's hill chart
      # @param todoset_id [Integer] todoset id ID
      # @param version_id [Integer] version id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_version(todoset_id:, version_id:, request_options: nil)
        with_operation(service: "hillcharts", operation: "get_version", is_mutation: false, resource_id: version_id) do
          http_get("/todosets/#{todoset_id}/hills/versions/#{version_id}.json", operation: "GetHillChartVersion", request_options: request_options).json(operation: "GetHillChartVersion")
        end
      end
    end
  end
end
