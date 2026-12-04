# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Webhooks operations
    #
    # @generated from OpenAPI spec
    class WebhooksService < BaseService

      # List all webhooks for a project
      # @param bucket_id [Integer] bucket id ID
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(bucket_id:, max_items: nil, request_options: nil)
        wrap_paginated(service: "webhooks", operation: "list", is_mutation: false, project_id: bucket_id) do
          paginate("/buckets/#{bucket_id}/webhooks.json", operation: "ListWebhooks", max_items: max_items, request_options: request_options)
        end
      end

      # Create a new webhook for a project
      # @param bucket_id [Integer] bucket id ID
      # @param payload_url [String] payload url
      # @param types [Array] types
      # @param active [Boolean, nil] active
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(bucket_id:, payload_url:, types:, active: nil, request_options: nil)
        with_operation(service: "webhooks", operation: "create", is_mutation: true, project_id: bucket_id) do
          http_post("/buckets/#{bucket_id}/webhooks.json", body: compact_params(payload_url: payload_url, types: types, active: active), operation: "CreateWebhook", request_options: request_options).json(operation: "CreateWebhook")
        end
      end

      # Get a single webhook by id
      # @param webhook_id [Integer] webhook id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(webhook_id:, request_options: nil)
        with_operation(service: "webhooks", operation: "get", is_mutation: false, resource_id: webhook_id) do
          http_get("/webhooks/#{webhook_id}", operation: "GetWebhook", request_options: request_options).json(operation: "GetWebhook")
        end
      end

      # Update an existing webhook
      # @param webhook_id [Integer] webhook id ID
      # @param payload_url [String, nil] payload url
      # @param types [Array, nil] types
      # @param active [Boolean, nil] active
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(webhook_id:, payload_url: nil, types: nil, active: nil, request_options: nil)
        with_operation(service: "webhooks", operation: "update", is_mutation: true, resource_id: webhook_id) do
          http_put("/webhooks/#{webhook_id}", body: compact_params(payload_url: payload_url, types: types, active: active), operation: "UpdateWebhook", request_options: request_options).json(operation: "UpdateWebhook")
        end
      end

      # Delete a webhook
      # @param webhook_id [Integer] webhook id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete(webhook_id:, request_options: nil)
        with_operation(service: "webhooks", operation: "delete", is_mutation: true, resource_id: webhook_id) do
          http_delete("/webhooks/#{webhook_id}", request_options: request_options, operation: "DeleteWebhook")
          nil
        end
      end
    end
  end
end
