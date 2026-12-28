# frozen_string_literal: true

require "uri"

module Basecamp
  module Services
    # Service for Campfires operations
    #
    # @generated from OpenAPI spec
    class CampfiresService < BaseService

      # List all chatbots for a campfire
      # @param bucket_id [Integer] bucket id ID
      # @param campfire_id [Integer] campfire id ID
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_chatbots(bucket_id:, campfire_id:, max_items: nil, request_options: nil)
        wrap_paginated(service: "campfires", operation: "list_chatbots", is_mutation: false, project_id: bucket_id, resource_id: campfire_id) do
          paginate("/buckets/#{bucket_id}/chats/#{campfire_id}/integrations.json", operation: "ListChatbots", max_items: max_items, request_options: request_options)
        end
      end

      # List all chatbots for a campfire
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param bucket_id [Integer] bucket id ID
      # @param campfire_id [Integer] campfire id ID
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_chatbots_page(bucket_id:, campfire_id:, continuation: nil, request_options: nil)
        with_operation(service: "campfires", operation: "list_chatbots", is_mutation: false, project_id: bucket_id, resource_id: campfire_id) do
          read_page("/buckets/#{bucket_id}/chats/#{campfire_id}/integrations.json", operation: "ListChatbots", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new chatbot for a campfire
      # @param bucket_id [Integer] bucket id ID
      # @param campfire_id [Integer] campfire id ID
      # @param service_name [String] service name
      # @param command_url [String, nil] command url
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_chatbot(bucket_id:, campfire_id:, service_name:, command_url: nil, request_options: nil)
        with_operation(service: "campfires", operation: "create_chatbot", is_mutation: true, project_id: bucket_id, resource_id: campfire_id) do
          http_post("/buckets/#{bucket_id}/chats/#{campfire_id}/integrations.json", body: compact_params(service_name: service_name, command_url: command_url), operation: "CreateChatbot", request_options: request_options).json(operation: "CreateChatbot")
        end
      end

      # Get a chatbot by ID
      # @param bucket_id [Integer] bucket id ID
      # @param campfire_id [Integer] campfire id ID
      # @param chatbot_id [Integer] chatbot id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_chatbot(bucket_id:, campfire_id:, chatbot_id:, request_options: nil)
        with_operation(service: "campfires", operation: "get_chatbot", is_mutation: false, project_id: bucket_id, resource_id: chatbot_id) do
          http_get("/buckets/#{bucket_id}/chats/#{campfire_id}/integrations/#{chatbot_id}.json", operation: "GetChatbot", request_options: request_options).json(operation: "GetChatbot")
        end
      end

      # Update an existing chatbot
      # @param bucket_id [Integer] bucket id ID
      # @param campfire_id [Integer] campfire id ID
      # @param chatbot_id [Integer] chatbot id ID
      # @param service_name [String] service name
      # @param command_url [String, nil] command url
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_chatbot(bucket_id:, campfire_id:, chatbot_id:, service_name:, command_url: nil, request_options: nil)
        with_operation(service: "campfires", operation: "update_chatbot", is_mutation: true, project_id: bucket_id, resource_id: chatbot_id) do
          http_put("/buckets/#{bucket_id}/chats/#{campfire_id}/integrations/#{chatbot_id}.json", body: compact_params(service_name: service_name, command_url: command_url), operation: "UpdateChatbot", request_options: request_options).json(operation: "UpdateChatbot")
        end
      end

      # Delete a chatbot
      # @param bucket_id [Integer] bucket id ID
      # @param campfire_id [Integer] campfire id ID
      # @param chatbot_id [Integer] chatbot id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete_chatbot(bucket_id:, campfire_id:, chatbot_id:, request_options: nil)
        with_operation(service: "campfires", operation: "delete_chatbot", is_mutation: true, project_id: bucket_id, resource_id: chatbot_id) do
          http_delete("/buckets/#{bucket_id}/chats/#{campfire_id}/integrations/#{chatbot_id}.json", request_options: request_options, operation: "DeleteChatbot")
          nil
        end
      end

      # List all campfires across the account
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "campfires", operation: "list", is_mutation: false) do
          params = compact_query_params(page: page)
          paginate("/chats.json", params: params, operation: "ListCampfires", max_items: max_items, request_options: request_options)
        end
      end

      # List all campfires across the account
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(page: nil, continuation: nil, request_options: nil)
        with_operation(service: "campfires", operation: "list", is_mutation: false) do
          params = compact_query_params(page: page)
          read_page("/chats.json", params: params, operation: "ListCampfires", continuation: continuation, request_options: request_options)
        end
      end

      # Get a campfire by ID
      # @param campfire_id [Integer] campfire id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(campfire_id:, request_options: nil)
        with_operation(service: "campfires", operation: "get", is_mutation: false, resource_id: campfire_id) do
          http_get("/chats/#{campfire_id}.json", operation: "GetCampfire", request_options: request_options).json(operation: "GetCampfire")
        end
      end

      # List all lines (messages) in a campfire
      # @param campfire_id [Integer] campfire id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_lines(campfire_id:, sort: nil, direction: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "campfires", operation: "list_lines", is_mutation: false, resource_id: campfire_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          paginate("/chats/#{campfire_id}/lines.json", params: params, operation: "ListCampfireLines", max_items: max_items, request_options: request_options)
        end
      end

      # List all lines (messages) in a campfire
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param campfire_id [Integer] campfire id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_lines_page(campfire_id:, sort: nil, direction: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "campfires", operation: "list_lines", is_mutation: false, resource_id: campfire_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          read_page("/chats/#{campfire_id}/lines.json", params: params, operation: "ListCampfireLines", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new line (message) in a campfire
      # @param campfire_id [Integer] campfire id ID
      # @param content [String, nil] The message. Required unless `type` is `upload`, which ignores it.
      # @param content_type [String, nil] content type
      # @param original_id [Integer, nil] The ID of the line this one replies to. It must be a line in the same
      #   Campfire (or Ping) that is not trashed or deleted, or the create answers
      #   422 (BC3 #14461).
      # @param excerpt [String, nil] The part of the original line being replied to, kept with the reply.
      #   Only used with `original_id`.
      # @param uuid [String, nil] A unique string the caller generates for this line, up to 255
      #   characters. Repeating a create with the same `uuid` and `content_type`
      #   answers 201 with the line the first attempt created, instead of creating
      #   another; lines are matched per person within a Campfire for one day.
      #   While the first attempt is still running, a repeat can answer 422; send
      #   it again. Without a `uuid`, every request creates a line.
      # @param type [String, nil] What to post, when it isn't text: `upload` for one line of files already
      #   uploaded, or `integration_command` for a chatbot's command. Leave it out
      #   for text.
      # @param name [String, nil] The label of a line of files, such as "2 images". Required with a `type`
      #   of `upload`, and only used with it.
      # @param sgid [Array, nil] The `attachable_sgid` of each file, from CreateAttachment. Only used with
      #   a `type` of `upload`. A file that can't be used is left off; when none
      #   can, the create answers 422.
      # @param service_name [String, nil] The chatbot's name. Required with a `type` of `integration_command`, and
      #   only used with it. `content` is then the message as typed, such as
      #   "!deploy beta".
      # @param command [String, nil] The words after the chatbot's name, such as "beta" in "!deploy beta".
      #   Only used with a `type` of `integration_command`.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash, nil] response data, or nil when there is none
      def create_line(campfire_id:, content: nil, content_type: nil, original_id: nil, excerpt: nil, uuid: nil, type: nil, name: nil, sgid: nil, service_name: nil, command: nil, request_options: nil)
        with_operation(service: "campfires", operation: "create_line", is_mutation: true, resource_id: campfire_id) do
          http_post("/chats/#{campfire_id}/lines.json", body: compact_params(content: content, content_type: content_type, original_id: original_id, excerpt: excerpt, uuid: uuid, type: type, name: name, sgid: sgid, service_name: service_name, command: command), operation: "CreateCampfireLine", request_options: request_options).json(operation: "CreateCampfireLine", may_be_empty: true)
        end
      end

      # Get a campfire line by ID
      # @param campfire_id [Integer] campfire id ID
      # @param line_id [Integer] line id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_line(campfire_id:, line_id:, request_options: nil)
        with_operation(service: "campfires", operation: "get_line", is_mutation: false, resource_id: line_id) do
          http_get("/chats/#{campfire_id}/lines/#{line_id}.json", operation: "GetCampfireLine", request_options: request_options).json(operation: "GetCampfireLine")
        end
      end

      # Update an existing campfire line; the content is always treated as rich text (HTML).
      # @param campfire_id [Integer] campfire id ID
      # @param line_id [Integer] line id ID
      # @param content [String] The new line content, interpreted as rich text (HTML)
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_line(campfire_id:, line_id:, content:, request_options: nil)
        with_operation(service: "campfires", operation: "update_line", is_mutation: true, resource_id: line_id) do
          http_put("/chats/#{campfire_id}/lines/#{line_id}.json", body: compact_params(content: content), operation: "UpdateCampfireLine", request_options: request_options).json(operation: "UpdateCampfireLine")
        end
      end

      # Delete a campfire line; allowed for the line's creator or an admin.
      # @param campfire_id [Integer] campfire id ID
      # @param line_id [Integer] line id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete_line(campfire_id:, line_id:, request_options: nil)
        with_operation(service: "campfires", operation: "delete_line", is_mutation: true, resource_id: line_id) do
          http_delete("/chats/#{campfire_id}/lines/#{line_id}.json", request_options: request_options, operation: "DeleteCampfireLine")
          nil
        end
      end

      # List uploaded files in a campfire
      # @param campfire_id [Integer] campfire id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_uploads(campfire_id:, sort: nil, direction: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "campfires", operation: "list_uploads", is_mutation: false, resource_id: campfire_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          paginate("/chats/#{campfire_id}/uploads.json", params: params, operation: "ListCampfireUploads", max_items: max_items, request_options: request_options)
        end
      end

      # List uploaded files in a campfire
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param campfire_id [Integer] campfire id ID
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_uploads_page(campfire_id:, sort: nil, direction: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "campfires", operation: "list_uploads", is_mutation: false, resource_id: campfire_id) do
          params = compact_query_params(sort: sort, direction: direction, page: page)
          read_page("/chats/#{campfire_id}/uploads.json", params: params, operation: "ListCampfireUploads", continuation: continuation, request_options: request_options)
        end
      end

      # Upload a file to a campfire
      # @param campfire_id [Integer] campfire id ID
      # @param data [String, IO, Basecamp::RequestBody] Binary file data to upload: bytes, an IO, or a
      #   RequestBody (a file or a stream factory, with optional length and on_progress) so a large
      #   upload is never held in memory
      # @param content_type [String] MIME type of the file (e.g., "application/pdf", "image/png")
      # @param name [String] Filename for the uploaded file (e.g. "report.pdf").
      # @param uuid [String, nil] A unique string the caller generates for this upload, up to 255
      #   characters, as on CreateCampfireLine: the line carries it back, and
      #   repeating the upload with it within a day answers with the line the first
      #   attempt created.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_upload(campfire_id:, data:, content_type:, name:, uuid: nil, request_options: nil)
        with_operation(service: "campfires", operation: "create_upload", is_mutation: true, resource_id: campfire_id) do
          http_post_raw("/chats/#{campfire_id}/uploads.json?#{URI.encode_www_form(compact_query_params(name: name, uuid: uuid))}", body: data, content_type: content_type, operation: "CreateCampfireUpload", request_options: request_options).json(operation: "CreateCampfireUpload")
        end
      end
    end
  end
end
