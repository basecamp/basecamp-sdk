# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Subscriptions operations
    #
    # @generated from OpenAPI spec
    class SubscriptionsService < BaseService

      # Get subscription information for a recording
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(recording_id:, request_options: nil)
        with_operation(service: "subscriptions", operation: "get", is_mutation: false, resource_id: recording_id) do
          http_get("/recordings/#{recording_id}/subscription.json", operation: "GetSubscription", request_options: request_options).json(operation: "GetSubscription")
        end
      end

      # Subscribe the current user to a recording
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def subscribe(recording_id:, request_options: nil)
        with_operation(service: "subscriptions", operation: "subscribe", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/subscription.json", operation: "Subscribe", request_options: request_options).json(operation: "Subscribe")
        end
      end

      # Update subscriptions by adding or removing specific users
      # @param recording_id [Integer] recording id ID
      # @param subscriptions [Array, nil] subscriptions
      # @param unsubscriptions [Array, nil] unsubscriptions
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(recording_id:, subscriptions: nil, unsubscriptions: nil, request_options: nil)
        with_operation(service: "subscriptions", operation: "update", is_mutation: true, resource_id: recording_id) do
          http_put("/recordings/#{recording_id}/subscription.json", body: compact_params(subscriptions: subscriptions, unsubscriptions: unsubscriptions), operation: "UpdateSubscription", request_options: request_options).json(operation: "UpdateSubscription")
        end
      end

      # Unsubscribe the current user from a recording
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def unsubscribe(recording_id:, request_options: nil)
        with_operation(service: "subscriptions", operation: "unsubscribe", is_mutation: true, resource_id: recording_id) do
          http_delete("/recordings/#{recording_id}/subscription.json", request_options: request_options, operation: "Unsubscribe")
          nil
        end
      end
    end
  end
end
