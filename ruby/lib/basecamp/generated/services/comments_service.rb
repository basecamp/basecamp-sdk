# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Comments operations
    #
    # @generated from OpenAPI spec
    class CommentsService < BaseService

      # Get a single comment by id
      # @param comment_id [Integer] comment id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(comment_id:, request_options: nil)
        with_operation(service: "comments", operation: "get", is_mutation: false, resource_id: comment_id) do
          http_get("/comments/#{comment_id}.json", operation: "GetComment", request_options: request_options).json(operation: "GetComment")
        end
      end

      # Update an existing comment
      # @param comment_id [Integer] comment id ID
      # @param content [String] content
      # @param content_version [String, nil] The `content_version` of the read this update is based on. When the
      #   comment has been edited since, Basecamp answers 409
      #   (ContentVersionConflictError) and saves nothing. Send the version you read,
      #   never one fetched just to send: a fresh version always matches, and the
      #   update then erases the edit it should have stopped at. Omitted, the update
      #   goes through unchecked.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(comment_id:, content:, content_version: nil, request_options: nil)
        with_operation(service: "comments", operation: "update", is_mutation: true, resource_id: comment_id) do
          http_put("/comments/#{comment_id}.json", body: compact_params(content: content, content_version: content_version), operation: "UpdateComment", request_options: request_options).json(operation: "UpdateComment")
        end
      end

      # List comments on a recording
      # @param recording_id [Integer] recording id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(recording_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "comments", operation: "list", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          paginate("/recordings/#{recording_id}/comments.json", params: params, operation: "ListComments", max_items: max_items, request_options: request_options)
        end
      end

      # List comments on a recording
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
      def list_page(recording_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "comments", operation: "list", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          read_page("/recordings/#{recording_id}/comments.json", params: params, operation: "ListComments", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new comment on a recording, optionally as a reply to another one
      # @param recording_id [Integer] recording id ID
      # @param content [String] content
      # @param original_id [Integer, nil] The ID of the comment this one replies to. It must be another comment on
      #   the same recording that is not trashed or deleted, or the create answers
      #   404 and posts nothing (BC3 #14768).
      # @param excerpt [String, nil] The part of the original comment being replied to, as plain text, kept
      #   with the reply and shown instead of the whole original. Basecamp stores it
      #   as sent, without checking that the original contains it. Only used with
      #   `original_id`.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(recording_id:, content:, original_id: nil, excerpt: nil, request_options: nil)
        with_operation(service: "comments", operation: "create", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/comments.json", body: compact_params(content: content, original_id: original_id, excerpt: excerpt), operation: "CreateComment", request_options: request_options).json(operation: "CreateComment")
        end
      end
    end
  end
end
