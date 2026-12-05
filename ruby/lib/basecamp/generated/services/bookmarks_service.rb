# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Bookmarks operations
    #
    # @generated from OpenAPI spec
    class BookmarksService < BaseService

      # List the current user's bookmarks, most recently bookmarked first (paginated).
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_my_bookmarks(page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "bookmarks", operation: "list_my_bookmarks", is_mutation: false) do
          params = compact_query_params(page: page)
          paginate("/my/bookmarks.json", params: params, operation: "ListMyBookmarks", max_items: max_items, request_options: request_options)
        end
      end

      # List the current user's bookmarks, most recently bookmarked first (paginated).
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
      def list_my_bookmarks_page(page: nil, continuation: nil, request_options: nil)
        with_operation(service: "bookmarks", operation: "list_my_bookmarks", is_mutation: false) do
          params = compact_query_params(page: page)
          read_page("/my/bookmarks.json", params: params, operation: "ListMyBookmarks", continuation: continuation, request_options: request_options)
        end
      end

      # Bookmark a readable (a recording or a project) for the current user, by
      # @param readable_sgid [String] The readable's signed global id (`readable_sgid`).
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def bookmark_readable(readable_sgid:, request_options: nil)
        with_operation(service: "bookmarks", operation: "bookmark_readable", is_mutation: true) do
          http_put("/my/bookmarks/#{path_segment(readable_sgid)}.json", request_options: request_options, operation: "BookmarkReadable")
          nil
        end
      end

      # Bookmark a readable (a recording or a project) for the current user, by
      #
      # Sent to a server-provided Bookmark link rather than built from ids: the
      # same request, hooks and response as {#bookmark_readable} (SPEC.md section 24).
      # @param link [Basecamp::Links::BookmarkLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a Bookmark link for this client's
      #   origin and account; nothing is sent
      def bookmark_readable_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::BookmarkLink)
        with_operation(service: "bookmarks", operation: "bookmark_readable", is_mutation: true) do
          http_put(url, request_options: request_options, operation: "BookmarkReadable")
          nil
        end
      end

      # Report whether the current user has bookmarked the recording.
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_bookmark(recording_id:, request_options: nil)
        with_operation(service: "bookmarks", operation: "get_bookmark", is_mutation: false, resource_id: recording_id) do
          http_get("/recordings/#{recording_id}/bookmark.json", operation: "GetBookmark", request_options: request_options).json(operation: "GetBookmark")
        end
      end

      # Report whether the current user has bookmarked the recording.
      #
      # Sent to a server-provided Bookmark link rather than built from ids: the
      # same request, hooks and response as {#get_bookmark} (SPEC.md section 24).
      # @param link [Basecamp::Links::BookmarkLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      # @raise [Basecamp::UsageError] when the link is not a Bookmark link for this client's
      #   origin and account; nothing is sent
      def get_bookmark_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::BookmarkLink)
        with_operation(service: "bookmarks", operation: "get_bookmark", is_mutation: false) do
          http_get(url, operation: "GetBookmark", request_options: request_options).json(operation: "GetBookmark")
        end
      end

      # Bookmark a recording for the current user.
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_bookmark(recording_id:, request_options: nil)
        with_operation(service: "bookmarks", operation: "create_bookmark", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/bookmark.json", operation: "CreateBookmark", request_options: request_options).json(operation: "CreateBookmark")
        end
      end

      # Remove the current user's bookmark from a recording (returns 204 No Content).
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete_bookmark(recording_id:, request_options: nil)
        with_operation(service: "bookmarks", operation: "delete_bookmark", is_mutation: true, resource_id: recording_id) do
          http_delete("/recordings/#{recording_id}/bookmark.json", request_options: request_options, operation: "DeleteBookmark")
          nil
        end
      end

      # Remove the current user's bookmark from a recording (returns 204 No Content).
      #
      # Sent to a server-provided Bookmark link rather than built from ids: the
      # same request, hooks and response as {#delete_bookmark} (SPEC.md section 24).
      # @param link [Basecamp::Links::BookmarkLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a Bookmark link for this client's
      #   origin and account; nothing is sent
      def delete_bookmark_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::BookmarkLink)
        with_operation(service: "bookmarks", operation: "delete_bookmark", is_mutation: true) do
          http_delete(url, request_options: request_options, operation: "DeleteBookmark")
          nil
        end
      end
    end
  end
end
