# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Todolists operations
    #
    # @generated from OpenAPI spec
    class TodolistsService < BaseService

      # Get a single todolist or todolist group by id
      # @param id [Integer] id ID
      # @param expanded [Boolean, nil] When true, the response also carries what the list holds, so one request
      #   renders a whole list: `remaining_todos`, `plain_text_description` (when the
      #   list has a description), and, for a to-do list but not a group, its
      #   `groups` (each expanded the same way) and `recently_completed_todos`.
      #   Only this read honors it: BC3's `todolists#show` casts `expanded` to a
      #   boolean, and no other route that renders a Todolist passes it.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(id:, expanded: nil, request_options: nil)
        with_operation(service: "todolists", operation: "get", is_mutation: false, resource_id: id) do
          http_get("/todolists/#{id}.json", params: compact_query_params(expanded: expanded), operation: "GetTodolistOrGroup", request_options: request_options).json(operation: "GetTodolistOrGroup")
        end
      end

      # Replace a todolist (or todolist group) with a new complete representation.
      # @param id [Integer] id ID
      # @param name [String] Name - presence-validated server-side, so an empty one is a 422. Required on replace; an update that omits it keeps the name
      # @param description [String, nil] Description (rich text HTML) - writable for a todolist group as well as a todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's update does when it is unset; the SDK's replace sends "" for an unset one, clearing it
      # @param track_todolist [Boolean, nil] true plots the list on the project's hill chart, false takes it off, and
      #   omitting it leaves the list as it is. Write-only: no response says whether
      #   a list is tracked. Ignored for a group, and where there is no hill chart or
      #   one the caller can't change.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def replace(id:, name:, description: nil, track_todolist: nil, request_options: nil)
        with_operation(service: "todolists", operation: "replace", is_mutation: true, resource_id: id) do
          http_put("/todolists/#{id}.json", body: explicit_clears(compact_params(name: name, description: description, track_todolist: track_todolist), clears: { description: "" }), operation: "UpdateTodolistOrGroup", request_options: request_options).json(operation: "UpdateTodolistOrGroup")
        end
      end

      # The partial sibling of {#replace}: sends exactly the members given, with
      # no explicit clears and no member required. Same request, hooks and
      # operation. Private: the update and edit composites send their one PUT
      # through it (SPEC.md section 18, Explicit Clears).
      # @param id [Integer] id ID
      # @param name [String, nil] Name - presence-validated server-side, so an empty one is a 422. Required on replace; an update that omits it keeps the name
      # @param description [String, nil] Description (rich text HTML) - writable for a todolist group as well as a todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's update does when it is unset; the SDK's replace sends "" for an unset one, clearing it
      # @param track_todolist [Boolean, nil] true plots the list on the project's hill chart, false takes it off, and
      #   omitting it leaves the list as it is. Write-only: no response says whether
      #   a list is tracked. Ignored for a group, and where there is no hill chart or
      #   one the caller can't change.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      private def replace_partial(id:, name: nil, description: nil, track_todolist: nil, request_options: nil)
        with_operation(service: "todolists", operation: "replace", is_mutation: true, resource_id: id) do
          http_put("/todolists/#{id}.json", body: compact_params(name: name, description: description, track_todolist: track_todolist), operation: "UpdateTodolistOrGroup", request_options: request_options).json(operation: "UpdateTodolistOrGroup")
        end
      end

      # Reposition a to-do list within its to-do set, or move it under another parent
      # @param todolist_id [Integer] todolist id ID
      # @param position [Integer] 1-based index among the lists `show_completed` counts, the moved list left out
      # @param show_completed [Boolean, nil] Which lists `position` counts: true counts every list, completed ones
      #   included. Omitted or false, it counts only incomplete lists. (Omitted on a
      #   request that carries a web session's cookie, it follows that session's "show
      #   completed lists" setting.)
      # @param parent_id [Integer, nil] The to-do set, or a to-do list, in the same project to move the list under
      #   instead of its current parent. Omitted, the list stays where it is. 422 when
      #   it is neither. An archived list answers 204 too, and nothing moves. For a
      #   to-do list group, the project's to-do set turns the group into a to-do list
      #   of its own.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def reposition(todolist_id:, position:, show_completed: nil, parent_id: nil, request_options: nil)
        with_operation(service: "todolists", operation: "reposition", is_mutation: true, resource_id: todolist_id) do
          http_put("/todosets/todolists/#{todolist_id}/position.json", body: compact_params(position: position, show_completed: show_completed, parent_id: parent_id), request_options: request_options, operation: "RepositionTodolist")
          nil
        end
      end

      # List todolists in a todoset
      # @param todoset_id [Integer] todoset id ID
      # @param status [String, nil] active|archived|trashed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(todoset_id:, status: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "todolists", operation: "list", is_mutation: false, resource_id: todoset_id) do
          params = compact_query_params(status: status, page: page)
          paginate("/todosets/#{todoset_id}/todolists.json", params: params, operation: "ListTodolists", max_items: max_items, request_options: request_options)
        end
      end

      # List todolists in a todoset
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param todoset_id [Integer] todoset id ID
      # @param status [String, nil] active|archived|trashed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(todoset_id:, status: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "todolists", operation: "list", is_mutation: false, resource_id: todoset_id) do
          params = compact_query_params(status: status, page: page)
          read_page("/todosets/#{todoset_id}/todolists.json", params: params, operation: "ListTodolists", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new todolist in a todoset
      # @param todoset_id [Integer] todoset id ID
      # @param name [String] name
      # @param description [String, nil] description
      # @param visible_to_clients [Boolean, nil] visible to clients
      # @param track_todolist [Boolean, nil] true plots the new list on the project's hill chart. Omitted, the list is
      #   not tracked. Ignored where there is no hill chart, or one the caller can't
      #   change. The response doesn't say whether the list is tracked.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(todoset_id:, name:, description: nil, visible_to_clients: nil, track_todolist: nil, request_options: nil)
        with_operation(service: "todolists", operation: "create", is_mutation: true, resource_id: todoset_id) do
          http_post("/todosets/#{todoset_id}/todolists.json", body: compact_params(name: name, description: description, visible_to_clients: visible_to_clients, track_todolist: track_todolist), operation: "CreateTodolist", request_options: request_options).json(operation: "CreateTodolist")
        end
      end
    end
  end
end
