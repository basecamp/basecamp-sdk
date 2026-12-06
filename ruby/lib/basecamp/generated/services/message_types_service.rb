# frozen_string_literal: true

module Basecamp
  module Services
    # Service for MessageTypes operations
    #
    # @generated from OpenAPI spec
    class MessageTypesService < BaseService

      # List message types in a project
      # @param bucket_id [Integer] bucket id ID
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(bucket_id:, max_items: nil, request_options: nil)
        wrap_paginated(service: "messagetypes", operation: "list", is_mutation: false, project_id: bucket_id) do
          paginate("/buckets/#{bucket_id}/categories.json", operation: "ListMessageTypes", max_items: max_items, request_options: request_options)
        end
      end

      # List message types in a project
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param bucket_id [Integer] bucket id ID
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(bucket_id:, continuation: nil, request_options: nil)
        with_operation(service: "messagetypes", operation: "list", is_mutation: false, project_id: bucket_id) do
          read_page("/buckets/#{bucket_id}/categories.json", operation: "ListMessageTypes", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new message type in a project
      # @param bucket_id [Integer] bucket id ID
      # @param name [String] name
      # @param icon [String] icon
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(bucket_id:, name:, icon:, request_options: nil)
        with_operation(service: "messagetypes", operation: "create", is_mutation: true, project_id: bucket_id) do
          http_post("/buckets/#{bucket_id}/categories.json", body: compact_params(name: name, icon: icon), operation: "CreateMessageType", request_options: request_options).json(operation: "CreateMessageType")
        end
      end

      # Get a single message type by id
      # @param bucket_id [Integer] bucket id ID
      # @param type_id [Integer] type id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(bucket_id:, type_id:, request_options: nil)
        with_operation(service: "messagetypes", operation: "get", is_mutation: false, project_id: bucket_id, resource_id: type_id) do
          http_get("/buckets/#{bucket_id}/categories/#{type_id}.json", operation: "GetMessageType", request_options: request_options).json(operation: "GetMessageType")
        end
      end

      # Update an existing message type
      # @param bucket_id [Integer] bucket id ID
      # @param type_id [Integer] type id ID
      # @param name [String, nil] name
      # @param icon [String, nil] icon
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(bucket_id:, type_id:, name: nil, icon: nil, request_options: nil)
        with_operation(service: "messagetypes", operation: "update", is_mutation: true, project_id: bucket_id, resource_id: type_id) do
          http_put("/buckets/#{bucket_id}/categories/#{type_id}.json", body: compact_params(name: name, icon: icon), operation: "UpdateMessageType", request_options: request_options).json(operation: "UpdateMessageType")
        end
      end

      # Delete a message type
      # @param bucket_id [Integer] bucket id ID
      # @param type_id [Integer] type id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete(bucket_id:, type_id:, request_options: nil)
        with_operation(service: "messagetypes", operation: "delete", is_mutation: true, project_id: bucket_id, resource_id: type_id) do
          http_delete("/buckets/#{bucket_id}/categories/#{type_id}.json", request_options: request_options, operation: "DeleteMessageType")
          nil
        end
      end
    end
  end
end
