# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Internal operations
    #
    # Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
    #
    # @generated from OpenAPI spec
    class InternalService < BaseService

      # Get the navigation menu's assignments: the current user's prioritized
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_navigation_assignments(request_options: nil)
        with_operation(service: "internal", operation: "get_navigation_assignments", is_mutation: false) do
          http_get("/my/navigation/assignment.json", operation: "GetNavigationAssignments", request_options: request_options).json(operation: "GetNavigationAssignments")
        end
      end

      # Get the navigation menu's Pings: the current user's unread Pings and, when
      #
      # Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens and other OAuth clients are refused (404). Unstable: may change or disappear without a major version.
      # @param limit [Integer, nil] How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of range.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_navigation_pings(limit: nil, request_options: nil)
        with_operation(service: "internal", operation: "get_navigation_pings", is_mutation: false) do
          http_get("/my/navigation/pings.json", params: compact_query_params(limit: limit), operation: "GetNavigationPings", request_options: request_options).json(operation: "GetNavigationPings")
        end
      end
    end
  end
end
