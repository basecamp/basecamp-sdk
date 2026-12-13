# frozen_string_literal: true

module Basecamp
  module Services
    # Service for MyAssignments operations
    #
    # @generated from OpenAPI spec
    class MyAssignmentsService < BaseService

      # List the to-dos and cards the current user assigned to other people that
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_my_assignings_by_project(max_items: nil, request_options: nil)
        wrap_paginated(service: "myassignments", operation: "list_my_assignings_by_project", is_mutation: false) do
          paginate("/my/assignings/buckets.json", operation: "ListMyAssigningsByProject", max_items: max_items, request_options: request_options)
        end
      end

      # List the to-dos and cards the current user assigned to other people that
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_my_assignings_by_project_page(continuation: nil, request_options: nil)
        with_operation(service: "myassignments", operation: "list_my_assignings_by_project", is_mutation: false) do
          read_page("/my/assignings/buckets.json", operation: "ListMyAssigningsByProject", continuation: continuation, request_options: request_options)
        end
      end

      # List the completed to-dos, cards and steps the current user assigned to
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_my_completed_assignings(page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "myassignments", operation: "list_my_completed_assignings", is_mutation: false) do
          params = compact_query_params(page: page)
          paginate("/my/assignings/completed.json", params: params, operation: "ListMyCompletedAssignings", max_items: max_items, request_options: request_options)
        end
      end

      # List the completed to-dos, cards and steps the current user assigned to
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
      def list_my_completed_assignings_page(page: nil, continuation: nil, request_options: nil)
        with_operation(service: "myassignments", operation: "list_my_completed_assignings", is_mutation: false) do
          params = compact_query_params(page: page)
          read_page("/my/assignings/completed.json", params: params, operation: "ListMyCompletedAssignings", continuation: continuation, request_options: request_options)
        end
      end

      # List the overdue to-dos, cards and steps the current user assigned to other
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_my_overdue_assignings(max_items: nil, request_options: nil)
        wrap_paginated(service: "myassignments", operation: "list_my_overdue_assignings", is_mutation: false) do
          paginate("/my/assignings/overdue.json", operation: "ListMyOverdueAssignings", max_items: max_items, request_options: request_options)
        end
      end

      # List the overdue to-dos, cards and steps the current user assigned to other
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_my_overdue_assignings_page(continuation: nil, request_options: nil)
        with_operation(service: "myassignments", operation: "list_my_overdue_assignings", is_mutation: false) do
          read_page("/my/assignings/overdue.json", operation: "ListMyOverdueAssignings", continuation: continuation, request_options: request_options)
        end
      end

      # Get the current user's active assignments grouped into priorities and non_priorities.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_my_assignments(request_options: nil)
        with_operation(service: "myassignments", operation: "get_my_assignments", is_mutation: false) do
          http_get("/my/assignments.json", operation: "GetMyAssignments", request_options: request_options).json(operation: "GetMyAssignments")
        end
      end

      # List the current user's active assignments that aren't in Up Next, grouped
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_my_assignments_by_project(max_items: nil, request_options: nil)
        wrap_paginated(service: "myassignments", operation: "list_my_assignments_by_project", is_mutation: false) do
          paginate("/my/assignments/buckets.json", operation: "ListMyAssignmentsByProject", max_items: max_items, request_options: request_options)
        end
      end

      # List the current user's active assignments that aren't in Up Next, grouped
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_my_assignments_by_project_page(continuation: nil, request_options: nil)
        with_operation(service: "myassignments", operation: "list_my_assignments_by_project", is_mutation: false) do
          read_page("/my/assignments/buckets.json", operation: "ListMyAssignmentsByProject", continuation: continuation, request_options: request_options)
        end
      end

      # Get the current user's completed assignments.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def get_my_completed_assignments(request_options: nil)
        with_operation(service: "myassignments", operation: "get_my_completed_assignments", is_mutation: false) do
          http_get("/my/assignments/completed.json", operation: "GetMyCompletedAssignments", request_options: request_options).json(operation: "GetMyCompletedAssignments")
        end
      end

      # List the current user's completed assignments, most recently completed
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_my_completed_assignments(max_items: nil, request_options: nil)
        wrap_paginated(service: "myassignments", operation: "list_my_completed_assignments", is_mutation: false) do
          paginate("/my/assignments/completed.json?page=1", operation: "ListMyCompletedAssignments", max_items: max_items, request_options: request_options)
        end
      end

      # List the current user's completed assignments, most recently completed
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_my_completed_assignments_page(continuation: nil, request_options: nil)
        with_operation(service: "myassignments", operation: "list_my_completed_assignments", is_mutation: false) do
          read_page("/my/assignments/completed.json?page=1", operation: "ListMyCompletedAssignments", continuation: continuation, request_options: request_options)
        end
      end

      # Get the current user's assignments filtered by due date scope.
      # @param scope [String, nil] Filter by due date range: overdue, due_today, due_tomorrow,
      #   due_later_this_week, due_next_week, due_later
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def get_my_due_assignments(scope: nil, request_options: nil)
        with_operation(service: "myassignments", operation: "get_my_due_assignments", is_mutation: false) do
          http_get("/my/assignments/due.json", params: compact_query_params(scope: scope), operation: "GetMyDueAssignments", request_options: request_options).json(operation: "GetMyDueAssignments")
        end
      end

      # Add a recording to Up Next — the current user's ordered list of prioritized
      # @param id [Integer] The recording id to prioritize.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def prioritize_assignment(id:, request_options: nil)
        with_operation(service: "myassignments", operation: "prioritize_assignment", is_mutation: true) do
          http_post("/my/priorities.json", body: compact_params(id: id), request_options: request_options, operation: "PrioritizeAssignment")
          nil
        end
      end

      # Remove a recording from Up Next (returns 204 No Content). Exact-target:
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def deprioritize_assignment(recording_id:, request_options: nil)
        with_operation(service: "myassignments", operation: "deprioritize_assignment", is_mutation: true, resource_id: recording_id) do
          http_delete("/my/priorities/#{recording_id}.json", request_options: request_options, operation: "DeprioritizeAssignment")
          nil
        end
      end

      # Move an already-prioritized recording to a new 1-based position in Up Next
      # @param source_id [Integer] The recording id to move, chosen the same way as when prioritizing.
      # @param position [Integer] The 1-based position to move it to.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def reorder_up_next(source_id:, position:, request_options: nil)
        with_operation(service: "myassignments", operation: "reorder_up_next", is_mutation: true) do
          http_post("/my/priority_moves.json", body: compact_params(source_id: source_id, position: position), request_options: request_options, operation: "ReorderUpNext")
          nil
        end
      end
    end
  end
end
