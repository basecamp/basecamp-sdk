# frozen_string_literal: true

module Basecamp
  module Services
    # Service for MyAssignments operations
    #
    # @generated from OpenAPI spec
    class MyAssignmentsService < BaseService

      # Get the current user's active assignments grouped into priorities and non_priorities.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_my_assignments(request_options: nil)
        with_operation(service: "myassignments", operation: "get_my_assignments", is_mutation: false) do
          http_get("/my/assignments.json", operation: "GetMyAssignments", request_options: request_options).json(operation: "GetMyAssignments")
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
