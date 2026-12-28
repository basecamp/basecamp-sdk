# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Todos operations
    #
    # @generated from OpenAPI spec
    class TodosService < BaseService

      # List the to-dos directly under a project's to-do set, outside any to-do list
      # @param bucket_id [Integer] bucket id ID
      # @param todoset_id [Integer] todoset id ID
      # @param status [String, nil] active|archived|trashed
      # @param completed [Boolean, nil] completed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_todoset_todos(bucket_id:, todoset_id:, status: nil, completed: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "todos", operation: "list_todoset_todos", is_mutation: false, project_id: bucket_id, resource_id: todoset_id) do
          params = compact_query_params(status: status, completed: completed, page: page)
          paginate("/buckets/#{bucket_id}/todosets/#{todoset_id}/todos.json", params: params, operation: "ListTodosetTodos", max_items: max_items, request_options: request_options)
        end
      end

      # List the to-dos directly under a project's to-do set, outside any to-do list
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param bucket_id [Integer] bucket id ID
      # @param todoset_id [Integer] todoset id ID
      # @param status [String, nil] active|archived|trashed
      # @param completed [Boolean, nil] completed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_todoset_todos_page(bucket_id:, todoset_id:, status: nil, completed: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "todos", operation: "list_todoset_todos", is_mutation: false, project_id: bucket_id, resource_id: todoset_id) do
          params = compact_query_params(status: status, completed: completed, page: page)
          read_page("/buckets/#{bucket_id}/todosets/#{todoset_id}/todos.json", params: params, operation: "ListTodosetTodos", continuation: continuation, request_options: request_options)
        end
      end

      # Create a to-do directly under a project's to-do set, outside any to-do list.
      # @param bucket_id [Integer] bucket id ID
      # @param todoset_id [Integer] todoset id ID
      # @param content [String] content
      # @param description [String, nil] description
      # @param assignee_ids [Array, nil] assignee ids
      # @param completion_subscriber_ids [Array, nil] completion subscriber ids
      # @param notify [Boolean, nil] notify
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param starts_on [String, nil] starts on (YYYY-MM-DD)
      # @param repetition_schedule_attributes [Hash, nil] How a to-do repeats, as written on create and replace. BC3 permits exactly
      #   `schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
      #   derives the start date and time of day from the to-do's dates, and the
      #   days for every frequency but `every_day` and a `custom_month` without a
      #   week_instance, which take them from `schedule.days`. What it derives reads
      #   back in repetition_schedule rather than being written here.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_todoset_todo(bucket_id:, todoset_id:, content:, description: nil, assignee_ids: nil, completion_subscriber_ids: nil, notify: nil, due_on: nil, starts_on: nil, repetition_schedule_attributes: nil, request_options: nil)
        with_operation(service: "todos", operation: "create_todoset_todo", is_mutation: true, project_id: bucket_id, resource_id: todoset_id) do
          http_post("/buckets/#{bucket_id}/todosets/#{todoset_id}/todos.json", body: compact_params(content: content, description: description, assignee_ids: assignee_ids, completion_subscriber_ids: completion_subscriber_ids, notify: notify, due_on: due_on, starts_on: starts_on, repetition_schedule_attributes: repetition_schedule_attributes), operation: "CreateTodosetTodo", request_options: request_options).json(operation: "CreateTodosetTodo")
        end
      end

      # List todos in a todolist
      # @param todolist_id [Integer] todolist id ID
      # @param status [String, nil] active|archived|trashed
      # @param completed [Boolean, nil] completed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(todolist_id:, status: nil, completed: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "todos", operation: "list", is_mutation: false, resource_id: todolist_id) do
          params = compact_query_params(status: status, completed: completed, page: page)
          paginate("/todolists/#{todolist_id}/todos.json", params: params, operation: "ListTodos", max_items: max_items, request_options: request_options)
        end
      end

      # List todos in a todolist
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param todolist_id [Integer] todolist id ID
      # @param status [String, nil] active|archived|trashed
      # @param completed [Boolean, nil] completed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(todolist_id:, status: nil, completed: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "todos", operation: "list", is_mutation: false, resource_id: todolist_id) do
          params = compact_query_params(status: status, completed: completed, page: page)
          read_page("/todolists/#{todolist_id}/todos.json", params: params, operation: "ListTodos", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new todo in a todolist
      # @param todolist_id [Integer] todolist id ID
      # @param content [String] content
      # @param description [String, nil] description
      # @param assignee_ids [Array, nil] assignee ids
      # @param completion_subscriber_ids [Array, nil] completion subscriber ids
      # @param notify [Boolean, nil] notify
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param starts_on [String, nil] starts on (YYYY-MM-DD)
      # @param repetition_schedule_attributes [Hash, nil] How a to-do repeats, as written on create and replace. BC3 permits exactly
      #   `schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
      #   derives the start date and time of day from the to-do's dates, and the
      #   days for every frequency but `every_day` and a `custom_month` without a
      #   week_instance, which take them from `schedule.days`. What it derives reads
      #   back in repetition_schedule rather than being written here.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(todolist_id:, content:, description: nil, assignee_ids: nil, completion_subscriber_ids: nil, notify: nil, due_on: nil, starts_on: nil, repetition_schedule_attributes: nil, request_options: nil)
        with_operation(service: "todos", operation: "create", is_mutation: true, resource_id: todolist_id) do
          http_post("/todolists/#{todolist_id}/todos.json", body: compact_params(content: content, description: description, assignee_ids: assignee_ids, completion_subscriber_ids: completion_subscriber_ids, notify: notify, due_on: due_on, starts_on: starts_on, repetition_schedule_attributes: repetition_schedule_attributes), operation: "CreateTodo", request_options: request_options).json(operation: "CreateTodo")
        end
      end

      # Get a single todo by id, even one in the trash: its `status` is then `trashed`.
      # @param todo_id [Integer] todo id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(todo_id:, request_options: nil)
        with_operation(service: "todos", operation: "get", is_mutation: false, resource_id: todo_id) do
          http_get("/todos/#{todo_id}.json", operation: "GetTodo", request_options: request_options).json(operation: "GetTodo")
        end
      end

      # Replace a todo with a new complete representation.
      # @param todo_id [Integer] todo id ID
      # @param content [String] content
      # @param description [String, nil] description
      # @param assignee_ids [Array, nil] assignee ids
      # @param completion_subscriber_ids [Array, nil] completion subscriber ids
      # @param notify [Boolean, nil] notify
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param starts_on [String, nil] starts on (YYYY-MM-DD)
      # @param repetition_schedule_attributes [Hash, nil] How a to-do repeats, as written on create and replace. BC3 permits exactly
      #   `schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
      #   derives the start date and time of day from the to-do's dates, and the
      #   days for every frequency but `every_day` and a `custom_month` without a
      #   week_instance, which take them from `schedule.days`. What it derives reads
      #   back in repetition_schedule rather than being written here.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def replace(todo_id:, content:, description: nil, assignee_ids: nil, completion_subscriber_ids: nil, notify: nil, due_on: nil, starts_on: nil, repetition_schedule_attributes: nil, request_options: nil)
        with_operation(service: "todos", operation: "replace", is_mutation: true, resource_id: todo_id) do
          http_put("/todos/#{todo_id}.json", body: explicit_clears(compact_params(content: content, description: description, assignee_ids: assignee_ids, completion_subscriber_ids: completion_subscriber_ids, notify: notify, due_on: due_on, starts_on: starts_on, repetition_schedule_attributes: repetition_schedule_attributes), clears: { description: "", assignee_ids: [], completion_subscriber_ids: [], due_on: "", starts_on: "" }, defaults: { due_on: :starts_on }), operation: "ReplaceTodo", request_options: request_options).json(operation: "ReplaceTodo")
        end
      end

      # The partial sibling of {#replace}: sends exactly the members given, with
      # no explicit clears and no member required. Same request, hooks and
      # operation. Private: the update and edit composites send their one PUT
      # through it (SPEC.md section 18, Explicit Clears).
      # @param todo_id [Integer] todo id ID
      # @param content [String, nil] content
      # @param description [String, nil] description
      # @param assignee_ids [Array, nil] assignee ids
      # @param completion_subscriber_ids [Array, nil] completion subscriber ids
      # @param notify [Boolean, nil] notify
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param starts_on [String, nil] starts on (YYYY-MM-DD)
      # @param repetition_schedule_attributes [Hash, nil] How a to-do repeats, as written on create and replace. BC3 permits exactly
      #   `schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
      #   derives the start date and time of day from the to-do's dates, and the
      #   days for every frequency but `every_day` and a `custom_month` without a
      #   week_instance, which take them from `schedule.days`. What it derives reads
      #   back in repetition_schedule rather than being written here.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      private def replace_partial(todo_id:, content: nil, description: nil, assignee_ids: nil, completion_subscriber_ids: nil, notify: nil, due_on: nil, starts_on: nil, repetition_schedule_attributes: nil, request_options: nil)
        with_operation(service: "todos", operation: "replace", is_mutation: true, resource_id: todo_id) do
          http_put("/todos/#{todo_id}.json", body: compact_params(content: content, description: description, assignee_ids: assignee_ids, completion_subscriber_ids: completion_subscriber_ids, notify: notify, due_on: due_on, starts_on: starts_on, repetition_schedule_attributes: repetition_schedule_attributes), operation: "ReplaceTodo", request_options: request_options).json(operation: "ReplaceTodo")
        end
      end

      # Mark a todo as complete
      # @param todo_id [Integer] todo id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def complete(todo_id:, request_options: nil)
        with_operation(service: "todos", operation: "complete", is_mutation: true, resource_id: todo_id) do
          http_post("/todos/#{todo_id}/completion.json", request_options: request_options, operation: "CompleteTodo")
          nil
        end
      end

      # Mark a todo as complete
      #
      # Sent to a server-provided TodoCompletion link rather than built from ids: the
      # same request, hooks and response as {#complete} (SPEC.md section 24).
      # @param link [Basecamp::Links::TodoCompletionLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a TodoCompletion link for this client's
      #   origin and account; nothing is sent
      def complete_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::TodoCompletionLink)
        with_operation(service: "todos", operation: "complete", is_mutation: true) do
          http_post(url, request_options: request_options, operation: "CompleteTodo")
          nil
        end
      end

      # Mark a todo as incomplete
      # @param todo_id [Integer] todo id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def uncomplete(todo_id:, request_options: nil)
        with_operation(service: "todos", operation: "uncomplete", is_mutation: true, resource_id: todo_id) do
          http_delete("/todos/#{todo_id}/completion.json", request_options: request_options, operation: "UncompleteTodo")
          nil
        end
      end

      # Mark a todo as incomplete
      #
      # Sent to a server-provided TodoCompletion link rather than built from ids: the
      # same request, hooks and response as {#uncomplete} (SPEC.md section 24).
      # @param link [Basecamp::Links::TodoCompletionLink, String] the link, as Basecamp sent it
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      # @raise [Basecamp::UsageError] when the link is not a TodoCompletion link for this client's
      #   origin and account; nothing is sent
      def uncomplete_by_link(link:, request_options: nil)
        url = link_url(link, Basecamp::Links::TodoCompletionLink)
        with_operation(service: "todos", operation: "uncomplete", is_mutation: true) do
          http_delete(url, request_options: request_options, operation: "UncompleteTodo")
          nil
        end
      end

      # Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.
      # @param todo_id [Integer] todo id ID
      # @param position [Integer] position
      # @param parent_id [Integer, nil] A to-do list, or the project's to-do set, in the same project, to move the
      #   todo into instead of its current parent. 422 when it is neither.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def reposition(todo_id:, position:, parent_id: nil, request_options: nil)
        with_operation(service: "todos", operation: "reposition", is_mutation: true, resource_id: todo_id) do
          http_put("/todos/#{todo_id}/position.json", body: compact_params(position: position, parent_id: parent_id), request_options: request_options, operation: "RepositionTodo")
          nil
        end
      end
    end
  end
end
