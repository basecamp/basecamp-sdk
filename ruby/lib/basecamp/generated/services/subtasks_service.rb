# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Subtasks operations
    #
    # @generated from OpenAPI spec
    class SubtasksService < BaseService

      # List a recording's subtasks, in position order
      # @param recording_id [Integer] recording id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(recording_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "subtasks", operation: "list", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          paginate("/recordings/#{recording_id}/subtasks.json", params: params, operation: "ListSubtasks", max_items: max_items, request_options: request_options)
        end
      end

      # List a recording's subtasks, in position order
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
        with_operation(service: "subtasks", operation: "list", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(page: page)
          read_page("/recordings/#{recording_id}/subtasks.json", params: params, operation: "ListSubtasks", continuation: continuation, request_options: request_options)
        end
      end

      # Create a subtask under a to-do or a card
      # @param recording_id [Integer] recording id ID
      # @param title [String] title
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param assignee_ids [Array, nil] assignee ids
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(recording_id:, title:, due_on: nil, assignee_ids: nil, request_options: nil)
        with_operation(service: "subtasks", operation: "create", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/subtasks.json", body: compact_params(title: title, due_on: due_on, assignee_ids: assignee_ids), operation: "CreateSubtask", request_options: request_options).json(operation: "CreateSubtask")
        end
      end

      # Get a subtask by ID
      # @param subtask_id [Integer] subtask id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(subtask_id:, request_options: nil)
        with_operation(service: "subtasks", operation: "get", is_mutation: false, resource_id: subtask_id) do
          http_get("/subtasks/#{subtask_id}.json", operation: "GetSubtask", request_options: request_options).json(operation: "GetSubtask")
        end
      end

      # Update a subtask
      # @param subtask_id [Integer] subtask id ID
      # @param title [String, nil] title
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param assignee_ids [Array, nil] assignee ids
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(subtask_id:, title: nil, due_on: nil, assignee_ids: nil, request_options: nil)
        with_operation(service: "subtasks", operation: "update", is_mutation: true, resource_id: subtask_id) do
          http_put("/subtasks/#{subtask_id}.json", body: compact_params(title: title, due_on: due_on, assignee_ids: assignee_ids), operation: "UpdateSubtask", request_options: request_options).json(operation: "UpdateSubtask")
        end
      end

      # Delete a subtask
      # @param subtask_id [Integer] subtask id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete(subtask_id:, request_options: nil)
        with_operation(service: "subtasks", operation: "delete", is_mutation: true, resource_id: subtask_id) do
          http_delete("/subtasks/#{subtask_id}.json", request_options: request_options, operation: "DeleteSubtask")
          nil
        end
      end

      # Mark a subtask as completed
      # @param subtask_id [Integer] subtask id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def complete(subtask_id:, request_options: nil)
        with_operation(service: "subtasks", operation: "complete", is_mutation: true, resource_id: subtask_id) do
          http_post("/subtasks/#{subtask_id}/completion.json", request_options: request_options, operation: "CompleteSubtask")
          nil
        end
      end

      # Mark a subtask as completed
      #
      # Sent to a server-provided SubtaskCompletion link rather than built from ids: the
      # same request, hooks and response as {#complete} (SPEC.md section 24).
      # @param link [Basecamp::Links::SubtaskCompletionLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a SubtaskCompletion link for this client's
      #   origin and account; nothing is sent
      def complete_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::SubtaskCompletionLink)
        with_operation(service: "subtasks", operation: "complete", is_mutation: true) do
          http_post(url, request_options: request_options, operation: "CompleteSubtask")
          nil
        end
      end

      # Mark a subtask as not completed
      # @param subtask_id [Integer] subtask id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def uncomplete(subtask_id:, request_options: nil)
        with_operation(service: "subtasks", operation: "uncomplete", is_mutation: true, resource_id: subtask_id) do
          http_delete("/subtasks/#{subtask_id}/completion.json", request_options: request_options, operation: "UncompleteSubtask")
          nil
        end
      end

      # Mark a subtask as not completed
      #
      # Sent to a server-provided SubtaskCompletion link rather than built from ids: the
      # same request, hooks and response as {#uncomplete} (SPEC.md section 24).
      # @param link [Basecamp::Links::SubtaskCompletionLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a SubtaskCompletion link for this client's
      #   origin and account; nothing is sent
      def uncomplete_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::SubtaskCompletionLink)
        with_operation(service: "subtasks", operation: "uncomplete", is_mutation: true) do
          http_delete(url, request_options: request_options, operation: "UncompleteSubtask")
          nil
        end
      end

      # Move a subtask to a new position among its siblings
      # @param subtask_id [Integer] subtask id ID
      # @param position [Integer] The 1-based position to move it to
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def reposition(subtask_id:, position:, request_options: nil)
        with_operation(service: "subtasks", operation: "reposition", is_mutation: true, resource_id: subtask_id) do
          http_put("/subtasks/#{subtask_id}/position.json", body: compact_params(position: position), request_options: request_options, operation: "RepositionSubtask")
          nil
        end
      end
    end
  end
end
