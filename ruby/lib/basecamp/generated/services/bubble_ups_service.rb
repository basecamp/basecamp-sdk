# frozen_string_literal: true

module Basecamp
  module Services
    # Service for BubbleUps operations
    #
    # @generated from OpenAPI spec
    class BubbleUpsService < BaseService

      # Report whether the recording is bubbled up for the current user, and when a
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_bubble_up(recording_id:, request_options: nil)
        with_operation(service: "bubbleups", operation: "get_bubble_up", is_mutation: false, resource_id: recording_id) do
          http_get("/recordings/#{recording_id}/bubble_up.json", operation: "GetBubbleUp", request_options: request_options).json(operation: "GetBubbleUp")
        end
      end

      # Report whether the recording is bubbled up for the current user, and when a
      #
      # Sent to a server-provided BubbleUp link rather than built from ids: the
      # same request, hooks and response as {#get_bubble_up} (SPEC.md section 24).
      # @param link [Basecamp::Links::BubbleUpLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      # @raise [Basecamp::UsageError] when the link is not a BubbleUp link for this client's
      #   origin and account; nothing is sent
      def get_bubble_up_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::BubbleUpLink)
        with_operation(service: "bubbleups", operation: "get_bubble_up", is_mutation: false) do
          http_get(url, operation: "GetBubbleUp", request_options: request_options).json(operation: "GetBubbleUp")
        end
      end

      # Bubble up a recording for the current user, resurfacing it in the current
      # @param recording_id [Integer] recording id ID
      # @param at [String, nil] Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling
      #   keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601
      #   date (e.g. `"2026-09-10"`) schedules it to resurface later. bc3 requires a
      #   value — omitting `at` errors server-side (`Date.iso8601(nil)`) — so send
      #   `"now"` for the immediate case.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def create_bubble_up(recording_id:, at: nil, request_options: nil)
        with_operation(service: "bubbleups", operation: "create_bubble_up", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/bubble_up.json", body: compact_params(at: at), request_options: request_options, operation: "CreateBubbleUp")
          nil
        end
      end

      # Bubble up a recording for the current user, resurfacing it in the current
      #
      # Sent to a server-provided BubbleUp link rather than built from ids: the
      # same request, hooks and response as {#create_bubble_up} (SPEC.md section 24).
      # @param link [Basecamp::Links::BubbleUpLink, String] the link, as Basecamp sent it
      # @param at [String, nil] Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling
      #   keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601
      #   date (e.g. `"2026-09-10"`) schedules it to resurface later. bc3 requires a
      #   value — omitting `at` errors server-side (`Date.iso8601(nil)`) — so send
      #   `"now"` for the immediate case.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a BubbleUp link for this client's
      #   origin and account; nothing is sent
      def create_bubble_up_by_link(link:, at: nil, request_options: nil)
        url = link_url(link, Basecamp::Links::BubbleUpLink)
        with_operation(service: "bubbleups", operation: "create_bubble_up", is_mutation: true) do
          http_post(url, body: compact_params(at: at), request_options: request_options, operation: "CreateBubbleUp")
          nil
        end
      end

      # Remove the current user's bubble-up from a recording (returns 204 No Content).
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete_bubble_up(recording_id:, request_options: nil)
        with_operation(service: "bubbleups", operation: "delete_bubble_up", is_mutation: true, resource_id: recording_id) do
          http_delete("/recordings/#{recording_id}/bubble_up.json", request_options: request_options, operation: "DeleteBubbleUp")
          nil
        end
      end

      # Remove the current user's bubble-up from a recording (returns 204 No Content).
      #
      # Sent to a server-provided BubbleUp link rather than built from ids: the
      # same request, hooks and response as {#delete_bubble_up} (SPEC.md section 24).
      # @param link [Basecamp::Links::BubbleUpLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a BubbleUp link for this client's
      #   origin and account; nothing is sent
      def delete_bubble_up_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::BubbleUpLink)
        with_operation(service: "bubbleups", operation: "delete_bubble_up", is_mutation: true) do
          http_delete(url, request_options: request_options, operation: "DeleteBubbleUp")
          nil
        end
      end
    end
  end
end
