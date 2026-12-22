# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Documents operations
    #
    # @generated from OpenAPI spec
    class DocumentsService < BaseService

      # Get a single document by id
      # @param document_id [Integer] document id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(document_id:, request_options: nil)
        with_operation(service: "documents", operation: "get", is_mutation: false, resource_id: document_id) do
          http_get("/documents/#{document_id}.json", operation: "GetDocument", request_options: request_options).json(operation: "GetDocument")
        end
      end

      # Replace a document with a new complete representation.
      # @param document_id [Integer] document id ID
      # @param title [String, nil] title
      # @param content [String, nil] content
      # @param content_version [String, nil] The `content_version` of the read this update is based on. When the
      #   document's title or content has been edited since, Basecamp answers 409
      #   (ContentVersionConflictError) and saves nothing. Send the version you read,
      #   never one fetched just to send: a fresh version always matches, and the
      #   update then erases the edit it should have stopped at. Omitted, the update
      #   goes through unchecked.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def replace(document_id:, title: nil, content: nil, content_version: nil, request_options: nil)
        with_operation(service: "documents", operation: "replace", is_mutation: true, resource_id: document_id) do
          http_put("/documents/#{document_id}.json", body: explicit_clears(compact_params(title: title, content: content, content_version: content_version), clears: { title: "", content: "" }), operation: "ReplaceDocument", request_options: request_options).json(operation: "ReplaceDocument")
        end
      end

      # The partial sibling of {#replace}: sends exactly the members given, with
      # no explicit clears and no member required. Same request, hooks and
      # operation. Private: the update and edit composites send their one PUT
      # through it (SPEC.md section 18, Explicit Clears).
      # @param document_id [Integer] document id ID
      # @param title [String, nil] title
      # @param content [String, nil] content
      # @param content_version [String, nil] The `content_version` of the read this update is based on. When the
      #   document's title or content has been edited since, Basecamp answers 409
      #   (ContentVersionConflictError) and saves nothing. Send the version you read,
      #   never one fetched just to send: a fresh version always matches, and the
      #   update then erases the edit it should have stopped at. Omitted, the update
      #   goes through unchecked.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      private def replace_partial(document_id:, title: nil, content: nil, content_version: nil, request_options: nil)
        with_operation(service: "documents", operation: "replace", is_mutation: true, resource_id: document_id) do
          http_put("/documents/#{document_id}.json", body: compact_params(title: title, content: content, content_version: content_version), operation: "ReplaceDocument", request_options: request_options).json(operation: "ReplaceDocument")
        end
      end

      # List documents in a vault
      # @param vault_id [Integer] vault id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(vault_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "documents", operation: "list", is_mutation: false, resource_id: vault_id) do
          params = compact_query_params(page: page)
          paginate("/vaults/#{vault_id}/documents.json", params: params, operation: "ListDocuments", max_items: max_items, request_options: request_options)
        end
      end

      # List documents in a vault
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param vault_id [Integer] vault id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(vault_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "documents", operation: "list", is_mutation: false, resource_id: vault_id) do
          params = compact_query_params(page: page)
          read_page("/vaults/#{vault_id}/documents.json", params: params, operation: "ListDocuments", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new document in a vault
      # @param vault_id [Integer] vault id ID
      # @param title [String] title
      # @param content [String, nil] content
      # @param status [String, nil] active|drafted
      # @param subscriptions [Array, nil] subscriptions
      # @param visible_to_clients [Boolean, nil] visible to clients
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(vault_id:, title:, content: nil, status: nil, subscriptions: nil, visible_to_clients: nil, request_options: nil)
        with_operation(service: "documents", operation: "create", is_mutation: true, resource_id: vault_id) do
          http_post("/vaults/#{vault_id}/documents.json", body: compact_params(title: title, content: content, status: status, subscriptions: subscriptions, visible_to_clients: visible_to_clients), operation: "CreateDocument", request_options: request_options).json(operation: "CreateDocument")
        end
      end
    end
  end
end
