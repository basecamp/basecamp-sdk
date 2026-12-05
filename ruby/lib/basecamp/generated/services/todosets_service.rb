# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Todosets operations
    #
    # @generated from OpenAPI spec
    class TodosetsService < BaseService

      # Get a todoset (container for todolists in a project)
      # @param todoset_id [Integer] todoset id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(todoset_id:, request_options: nil)
        with_operation(service: "todosets", operation: "get", is_mutation: false, resource_id: todoset_id) do
          http_get("/todosets/#{todoset_id}.json", operation: "GetTodoset", request_options: request_options).json(operation: "GetTodoset")
        end
      end
    end
  end
end
