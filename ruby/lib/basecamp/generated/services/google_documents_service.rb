# frozen_string_literal: true

module Basecamp
  module Services
    # Service for GoogleDocuments operations
    #
    # @generated from OpenAPI spec
    class GoogleDocumentsService < BaseService

      # Create a new Google document in a vault.
      # @param bucket_id [Integer] bucket id ID
      # @param vault_id [Integer] vault id ID
      # @param url [String] url
      # @param document_type [String] One of "doc", "sheet", "slide", "other". Values from bc3
      #   app/models/google_document.rb (`enum :document_type`). On the way in an
      #   unrecognized value is rejected up front with a field-keyed 422
      #   ({"errors": {"document_type": ["is not a valid document type"]}}) rather
      #   than reaching validation.
      #   Open: Basecamp can add a value. A value this SDK does not list still decodes,
      #   keeps its exact string, and is sent back unchanged.
      # @param title [String, nil] title
      # @param description [String, nil] description
      # @param status [String, nil] active|drafted — defaults to drafted
      # @param subscriptions [Array, nil] subscriptions
      # @param visible_to_clients [Boolean, nil] Whether the document is visible to the project's clients. Applies only
      #   when creating directly in the tool's vault — an item created inside a
      #   folder inherits the folder's visibility and ignores this. A client caller
      #   always creates client-visible records regardless of what is sent.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_google_document(bucket_id:, vault_id:, url:, document_type:, title: nil, description: nil, status: nil, subscriptions: nil, visible_to_clients: nil, request_options: nil)
        with_operation(service: "googledocuments", operation: "create_google_document", is_mutation: true, project_id: bucket_id, resource_id: vault_id) do
          http_post("/buckets/#{bucket_id}/vaults/#{vault_id}/google_documents.json", body: compact_params(url: url, document_type: document_type, title: title, description: description, status: status, subscriptions: subscriptions, visible_to_clients: visible_to_clients), operation: "CreateGoogleDocument", request_options: request_options).json(operation: "CreateGoogleDocument")
        end
      end

      # Get a single Google document by id
      # @param google_document_id [Integer] google document id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_google_document(google_document_id:, request_options: nil)
        with_operation(service: "googledocuments", operation: "get_google_document", is_mutation: false, resource_id: google_document_id) do
          http_get("/google_documents/#{google_document_id}.json", operation: "GetGoogleDocument", request_options: request_options).json(operation: "GetGoogleDocument")
        end
      end

      # Update a Google document.
      # @param google_document_id [Integer] google document id ID
      # @param url [String] url
      # @param document_type [String] One of "doc", "sheet", "slide", "other". Values from bc3
      #   app/models/google_document.rb (`enum :document_type`). On the way in an
      #   unrecognized value is rejected up front with a field-keyed 422
      #   ({"errors": {"document_type": ["is not a valid document type"]}}) rather
      #   than reaching validation.
      #   Open: Basecamp can add a value. A value this SDK does not list still decodes,
      #   keeps its exact string, and is sent back unchanged.
      # @param title [String, nil] title
      # @param description [String, nil] description
      # @param status [String, nil] active|drafted
      # @param subscriptions [Array, nil] subscriptions
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_google_document(google_document_id:, url:, document_type:, title: nil, description: nil, status: nil, subscriptions: nil, request_options: nil)
        with_operation(service: "googledocuments", operation: "update_google_document", is_mutation: true, resource_id: google_document_id) do
          http_put("/google_documents/#{google_document_id}.json", body: compact_params(url: url, document_type: document_type, title: title, description: description, status: status, subscriptions: subscriptions), operation: "UpdateGoogleDocument", request_options: request_options).json(operation: "UpdateGoogleDocument")
        end
      end

      # List Google documents in a vault
      # @param vault_id [Integer] vault id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_google_documents(vault_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "googledocuments", operation: "list_google_documents", is_mutation: false, resource_id: vault_id) do
          params = compact_query_params(page: page)
          paginate("/vaults/#{vault_id}/google_documents.json", params: params, operation: "ListGoogleDocuments", max_items: max_items, request_options: request_options)
        end
      end

      # List Google documents in a vault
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
      def list_google_documents_page(vault_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "googledocuments", operation: "list_google_documents", is_mutation: false, resource_id: vault_id) do
          params = compact_query_params(page: page)
          read_page("/vaults/#{vault_id}/google_documents.json", params: params, operation: "ListGoogleDocuments", continuation: continuation, request_options: request_options)
        end
      end
    end
  end
end
