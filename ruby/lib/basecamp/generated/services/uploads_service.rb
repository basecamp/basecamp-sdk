# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Uploads operations
    #
    # @generated from OpenAPI spec
    class UploadsService < BaseService

      # Get a single upload by id
      # @param upload_id [Integer] upload id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(upload_id:, request_options: nil)
        with_operation(service: "uploads", operation: "get", is_mutation: false, resource_id: upload_id) do
          http_get("/uploads/#{upload_id}.json", operation: "GetUpload", request_options: request_options).json(operation: "GetUpload")
        end
      end

      # Update an existing upload
      # @param upload_id [Integer] upload id ID
      # @param description [String, nil] description
      # @param base_name [String, nil] base name
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(upload_id:, description: nil, base_name: nil, request_options: nil)
        with_operation(service: "uploads", operation: "update", is_mutation: true, resource_id: upload_id) do
          http_put("/uploads/#{upload_id}.json", body: compact_params(description: description, base_name: base_name), operation: "UpdateUpload", request_options: request_options).json(operation: "UpdateUpload")
        end
      end

      # List versions of an upload
      # @param upload_id [Integer] upload id ID
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_versions(upload_id:, max_items: nil, request_options: nil)
        wrap_paginated(service: "uploads", operation: "list_versions", is_mutation: false, resource_id: upload_id) do
          paginate("/uploads/#{upload_id}/versions.json", operation: "ListUploadVersions", max_items: max_items, request_options: request_options)
        end
      end

      # List versions of an upload
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param upload_id [Integer] upload id ID
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_versions_page(upload_id:, continuation: nil, request_options: nil)
        with_operation(service: "uploads", operation: "list_versions", is_mutation: false, resource_id: upload_id) do
          read_page("/uploads/#{upload_id}/versions.json", operation: "ListUploadVersions", continuation: continuation, request_options: request_options)
        end
      end

      # Replace an upload's file with a new version
      # @param upload_id [Integer] upload id ID
      # @param attachable_sgid [String] attachable sgid
      # @param base_name [String, nil] Omit to keep the uploaded file's own name. Sending "" also keeps it.
      # @param description [String, nil] Presence-aware: omit to carry the previous version's description forward,
      #   send "" to clear it, send a value to set it.
      # @param notify [String, nil] Who to notify: "default", "everyone", or "custom" (the people in subscriptions).
      #
      #   Omit both this and subscriptions to notify nobody. A subscriptions array sent
      #   without notify is read as "custom".
      # @param subscriptions [Array, nil] People to notify about the replacement and subscribe to the upload.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_version(upload_id:, attachable_sgid:, base_name: nil, description: nil, notify: nil, subscriptions: nil, request_options: nil)
        with_operation(service: "uploads", operation: "create_version", is_mutation: true, resource_id: upload_id) do
          http_post("/uploads/#{upload_id}/versions.json", body: compact_params(attachable_sgid: attachable_sgid, base_name: base_name, description: description, notify: notify, subscriptions: subscriptions), operation: "CreateUploadVersion", request_options: request_options).json(operation: "CreateUploadVersion")
        end
      end

      # List uploads in a vault
      # @param vault_id [Integer] vault id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(vault_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "uploads", operation: "list", is_mutation: false, resource_id: vault_id) do
          params = compact_query_params(page: page)
          paginate("/vaults/#{vault_id}/uploads.json", params: params, operation: "ListUploads", max_items: max_items, request_options: request_options)
        end
      end

      # List uploads in a vault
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
        with_operation(service: "uploads", operation: "list", is_mutation: false, resource_id: vault_id) do
          params = compact_query_params(page: page)
          read_page("/vaults/#{vault_id}/uploads.json", params: params, operation: "ListUploads", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new upload in a vault
      # @param vault_id [Integer] vault id ID
      # @param attachable_sgid [String] attachable sgid
      # @param description [String, nil] description
      # @param base_name [String, nil] base name
      # @param subscriptions [Array, nil] People to notify about the new upload and subscribe to it.
      # @param visible_to_clients [Boolean, nil] visible to clients
      # @param notify [String, nil] Who to notify: "default" (the project's subscribers, without clients),
      #   "everyone" (everyone on the project who can see it), or "custom" (the people
      #   in subscriptions). "default" and "everyone" leave out the caller.
      #
      #   Omit both this and subscriptions to notify nobody. A subscriptions array sent
      #   without notify is read as "custom".
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(vault_id:, attachable_sgid:, description: nil, base_name: nil, subscriptions: nil, visible_to_clients: nil, notify: nil, request_options: nil)
        with_operation(service: "uploads", operation: "create", is_mutation: true, resource_id: vault_id) do
          http_post("/vaults/#{vault_id}/uploads.json", body: compact_params(attachable_sgid: attachable_sgid, description: description, base_name: base_name, subscriptions: subscriptions, visible_to_clients: visible_to_clients, notify: notify), operation: "CreateUpload", request_options: request_options).json(operation: "CreateUpload")
        end
      end

      # Download an upload's file content in one call.
      # Fetches upload metadata, then delegates to the AccountClient download
      # primitive so the auth'd-hop + 302-follow flow lives in one place.
      # @param upload_id [Integer] upload id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options for the metadata read
      # @return [Basecamp::DownloadResult]
      def download(upload_id:, request_options: nil)
        with_operation(service: "uploads", operation: "download", is_mutation: false, resource_id: upload_id) do
          upload = get(upload_id: upload_id, request_options: request_options)
          url = upload["download_url"]
          raise UsageError.new("upload #{upload_id} has no download_url") if url.nil? || url.empty?

          result = @client.download_url(url)
          filename = upload["filename"]
          filename.to_s.empty? ? result : result.with(filename: filename)
        end
      end
    end
  end
end
