# frozen_string_literal: true

module Basecamp
  module Services
    # Service for TodolistGroups operations
    #
    # @generated from OpenAPI spec
    class TodolistGroupsService < BaseService

      # Set a to-do list group's color, and optionally its name, on the group's own route.
      # @param bucket_id [Integer] The project that holds the group.
      # @param todolist_id [Integer] The to-do list that holds the group.
      # @param group_id [Integer] group id ID
      # @param color [String] The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown, or "" to clear it. Anything else is a 422.
      # @param name [String, nil] The group's new name. Omitted, the name and description stay as they are. Sent, it erases the group's description.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(bucket_id:, todolist_id:, group_id:, color:, name: nil, request_options: nil)
        raise Basecamp::UsageError.new("color is required") if color.nil?

        with_operation(service: "todolistgroups", operation: "update", is_mutation: true, project_id: bucket_id, resource_id: group_id) do
          http_put("/buckets/#{bucket_id}/todolists/#{todolist_id}/groups/#{group_id}.json", body: compact_params(color: color, name: name), operation: "UpdateTodolistGroup", request_options: request_options).json(operation: "UpdateTodolistGroup")
        end
      end

      # Reposition a to-do list group within its list, or move it to another list in
      # @param group_id [Integer] group id ID
      # @param position [Integer] 1-based index among the list's groups
      # @param parent_id [Integer, nil] A to-do list in the same project to move the group into instead of the list
      #   that holds it. Omitted, the group stays in its list. 422 when it isn't one.
      #   An archived list answers 204 too, and the group isn't moved.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def reposition(group_id:, position:, parent_id: nil, request_options: nil)
        with_operation(service: "todolistgroups", operation: "reposition", is_mutation: true, resource_id: group_id) do
          http_put("/todolists/groups/#{group_id}/position.json", body: compact_params(position: position, parent_id: parent_id), request_options: request_options, operation: "RepositionTodolistGroup")
          nil
        end
      end

      # List groups in a todolist
      # @param todolist_id [Integer] todolist id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(todolist_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "todolistgroups", operation: "list", is_mutation: false, resource_id: todolist_id) do
          params = compact_query_params(page: page)
          paginate("/todolists/#{todolist_id}/groups.json", params: params, operation: "ListTodolistGroups", max_items: max_items, request_options: request_options)
        end
      end

      # List groups in a todolist
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param todolist_id [Integer] todolist id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(todolist_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "todolistgroups", operation: "list", is_mutation: false, resource_id: todolist_id) do
          params = compact_query_params(page: page)
          read_page("/todolists/#{todolist_id}/groups.json", params: params, operation: "ListTodolistGroups", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new group in a todolist
      # @param todolist_id [Integer] todolist id ID
      # @param name [String] name
      # @param color [String, nil] The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Anything else is a 422.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(todolist_id:, name:, color: nil, request_options: nil)
        with_operation(service: "todolistgroups", operation: "create", is_mutation: true, resource_id: todolist_id) do
          http_post("/todolists/#{todolist_id}/groups.json", body: compact_params(name: name, color: color), operation: "CreateTodolistGroup", request_options: request_options).json(operation: "CreateTodolistGroup")
        end
      end

      # Ungroup a to-do list group: move its to-dos into the list that holds it and
      # @param todolist_id [Integer] The to-do list that holds the group.
      # @param group_id [Integer] group id ID
      # @param parent_id [Integer, nil] Another to-do list, or a group, in the same project to move the to-dos
      #   into instead of the list that holds the group. BC3 looks it up among the
      #   project's to-do lists, groups included, and answers 404 when it isn't one.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def ungroup_todolist_group(todolist_id:, group_id:, parent_id: nil, request_options: nil)
        with_operation(service: "todolistgroups", operation: "ungroup_todolist_group", is_mutation: true, resource_id: group_id) do
          http_delete("/todolists/#{todolist_id}/groups/#{group_id}.json?ungroup=true", params: compact_query_params(parent_id: parent_id), request_options: request_options, operation: "UngroupTodolistGroup")
          nil
        end
      end
    end
  end
end
