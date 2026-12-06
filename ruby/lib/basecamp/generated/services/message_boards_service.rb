# frozen_string_literal: true

module Basecamp
  module Services
    # Service for MessageBoards operations
    #
    # @generated from OpenAPI spec
    class MessageBoardsService < BaseService

      # Get a message board
      # @param board_id [Integer] board id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(board_id:, request_options: nil)
        with_operation(service: "messageboards", operation: "get", is_mutation: false, resource_id: board_id) do
          http_get("/message_boards/#{board_id}.json", operation: "GetMessageBoard", request_options: request_options).json(operation: "GetMessageBoard")
        end
      end
    end
  end
end
