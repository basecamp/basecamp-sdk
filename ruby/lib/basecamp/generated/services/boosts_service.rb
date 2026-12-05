# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Boosts operations
    #
    # @generated from OpenAPI spec
    class BoostsService < BaseService

      # Get a single boost
      # @param boost_id [Integer] boost id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_boost(boost_id:, request_options: nil)
        with_operation(service: "boosts", operation: "get_boost", is_mutation: false, resource_id: boost_id) do
          http_get("/boosts/#{boost_id}.json", operation: "GetBoost", request_options: request_options).json(operation: "GetBoost")
        end
      end

      # Replace the content of a boost. Only the boost's creator may update it: an
      # @param boost_id [Integer] boost id ID
      # @param content [String] content
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_boost(boost_id:, content:, request_options: nil)
        with_operation(service: "boosts", operation: "update_boost", is_mutation: true, resource_id: boost_id) do
          http_put("/boosts/#{boost_id}.json", body: compact_params(content: content), operation: "UpdateBoost", request_options: request_options).json(operation: "UpdateBoost")
        end
      end

      # Delete a boost
      # @param boost_id [Integer] boost id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete_boost(boost_id:, request_options: nil)
        with_operation(service: "boosts", operation: "delete_boost", is_mutation: true, resource_id: boost_id) do
          http_delete("/boosts/#{boost_id}.json", request_options: request_options, operation: "DeleteBoost")
          nil
        end
      end

      # List boosts on a recording
      # @param recording_id [Integer] recording id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_recording_boosts(recording_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "boosts", operation: "list_recording_boosts", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          paginate("/recordings/#{recording_id}/boosts.json", params: params, operation: "ListRecordingBoosts", max_items: max_items, request_options: request_options)
        end
      end

      # List boosts on a recording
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
      def list_recording_boosts_page(recording_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "boosts", operation: "list_recording_boosts", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          read_page("/recordings/#{recording_id}/boosts.json", params: params, operation: "ListRecordingBoosts", continuation: continuation, request_options: request_options)
        end
      end

      # Create a boost on a recording
      # @param recording_id [Integer] recording id ID
      # @param content [String] content
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_recording_boost(recording_id:, content:, request_options: nil)
        with_operation(service: "boosts", operation: "create_recording_boost", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/boosts.json", body: compact_params(content: content), operation: "CreateRecordingBoost", request_options: request_options).json(operation: "CreateRecordingBoost")
        end
      end

      # List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.
      # @param recording_id [Integer] recording id ID
      # @param event_id [Integer] event id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_event_boosts(recording_id:, event_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "boosts", operation: "list_event_boosts", is_mutation: false, resource_id: event_id) do
          params = compact_query_params(page: page)
          paginate("/recordings/#{recording_id}/events/#{event_id}/boosts.json", params: params, operation: "ListEventBoosts", max_items: max_items, request_options: request_options)
        end
      end

      # List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param recording_id [Integer] recording id ID
      # @param event_id [Integer] event id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_event_boosts_page(recording_id:, event_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "boosts", operation: "list_event_boosts", is_mutation: false, resource_id: event_id) do
          params = compact_query_params(page: page)
          read_page("/recordings/#{recording_id}/events/#{event_id}/boosts.json", params: params, operation: "ListEventBoosts", continuation: continuation, request_options: request_options)
        end
      end

      # Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.
      # @param recording_id [Integer] recording id ID
      # @param event_id [Integer] event id ID
      # @param content [String] content
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_event_boost(recording_id:, event_id:, content:, request_options: nil)
        with_operation(service: "boosts", operation: "create_event_boost", is_mutation: true, resource_id: event_id) do
          http_post("/recordings/#{recording_id}/events/#{event_id}/boosts.json", body: compact_params(content: content), operation: "CreateEventBoost", request_options: request_options).json(operation: "CreateEventBoost")
        end
      end
    end
  end
end
