# frozen_string_literal: true

module Basecamp
  module Services
    # Service for CardSteps operations
    #
    # @generated from OpenAPI spec
    class CardStepsService < BaseService

      # Reposition a step within a card
      # @param card_id [Integer] card id ID
      # @param source_id [Integer] source id
      # @param position [Integer] The 1-based position to move it to (1 = top), the same `reposition_to`
      #   a to-do uses. bc3's doc said "Zero indexed" until BC3 #12659 corrected
      #   it; the server never was.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def reposition(card_id:, source_id:, position:, request_options: nil)
        with_operation(service: "cardsteps", operation: "reposition", is_mutation: true, resource_id: card_id) do
          http_post("/card_tables/cards/#{card_id}/positions.json", body: compact_params(source_id: source_id, position: position), request_options: request_options, operation: "RepositionCardStep")
          nil
        end
      end

      # Create a step on a card
      # @param card_id [Integer] card id ID
      # @param title [String] title
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param assignee_ids [Array, nil] assignee ids
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(card_id:, title:, due_on: nil, assignee_ids: nil, request_options: nil)
        with_operation(service: "cardsteps", operation: "create", is_mutation: true, resource_id: card_id) do
          http_post("/card_tables/cards/#{card_id}/steps.json", body: compact_params(title: title, due_on: due_on, assignee_ids: assignee_ids), operation: "CreateCardStep", request_options: request_options).json(operation: "CreateCardStep")
        end
      end

      # Get a step by ID
      # @param step_id [Integer] step id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(step_id:, request_options: nil)
        with_operation(service: "cardsteps", operation: "get", is_mutation: false, resource_id: step_id) do
          http_get("/card_tables/steps/#{step_id}.json", operation: "GetCardStep", request_options: request_options).json(operation: "GetCardStep")
        end
      end

      # Update an existing step
      # @param step_id [Integer] step id ID
      # @param title [String, nil] title
      # @param due_on [String, nil] due on (YYYY-MM-DD)
      # @param assignee_ids [Array, nil] assignee ids
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(step_id:, title: nil, due_on: nil, assignee_ids: nil, request_options: nil)
        with_operation(service: "cardsteps", operation: "update", is_mutation: true, resource_id: step_id) do
          http_put("/card_tables/steps/#{step_id}.json", body: compact_params(title: title, due_on: due_on, assignee_ids: assignee_ids), operation: "UpdateCardStep", request_options: request_options).json(operation: "UpdateCardStep")
        end
      end

      # Set card step completion status (PUT with completion: "on" to complete, "" to uncomplete)
      # @param step_id [Integer] step id ID
      # @param completion [String] Set to "on" to complete the step, "" (empty) to uncomplete
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def set_completion(step_id:, completion:, request_options: nil)
        with_operation(service: "cardsteps", operation: "set_completion", is_mutation: true, resource_id: step_id) do
          http_put("/card_tables/steps/#{step_id}/completions.json", body: compact_params(completion: completion), operation: "SetCardStepCompletion", request_options: request_options).json(operation: "SetCardStepCompletion")
        end
      end
    end
  end
end
