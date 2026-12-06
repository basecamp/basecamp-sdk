# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Tools operations
    #
    # @generated from OpenAPI spec
    class ToolsService < BaseService

      # Create a tool in a project dock
      # @param bucket_id [Integer] bucket id ID
      # @param tool_type [String] Tool type to add to the project dock. Values: Chat::Transcript|Inbox|Kanban::Board|Message::Board|Questionnaire|Schedule|Todoset|Vault.
      # @param title [String, nil] Title for the new tool. When omitted, Basecamp assigns the next available default title for the tool type.
      # @param visible_to_clients [Boolean, nil] Create the tool already visible to clients. Honored only for tool types that manage their own client visibility (Chat::Transcript, Kanban::Board), which otherwise start hidden; every other tool type ignores it and inherits the project default.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(bucket_id:, tool_type:, title: nil, visible_to_clients: nil, request_options: nil)
        with_operation(service: "tools", operation: "create", is_mutation: true, project_id: bucket_id) do
          http_post("/buckets/#{bucket_id}/dock/tools.json", body: compact_params(tool_type: tool_type, title: title, visible_to_clients: visible_to_clients), operation: "CreateTool", request_options: request_options).json(operation: "CreateTool")
        end
      end

      # Get a dock tool by id
      # @param tool_id [Integer] tool id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(tool_id:, request_options: nil)
        with_operation(service: "tools", operation: "get", is_mutation: false, resource_id: tool_id) do
          http_get("/dock/tools/#{tool_id}.json", operation: "GetTool", request_options: request_options).json(operation: "GetTool")
        end
      end

      # Update (rename) an existing tool
      # @param tool_id [Integer] tool id ID
      # @param title [String] title
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(tool_id:, title:, request_options: nil)
        with_operation(service: "tools", operation: "update", is_mutation: true, resource_id: tool_id) do
          http_put("/dock/tools/#{tool_id}.json", body: compact_params(title: title), operation: "UpdateTool", request_options: request_options).json(operation: "UpdateTool")
        end
      end

      # Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool (returns 204 No Content either way).
      # @param tool_id [Integer] tool id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def delete(tool_id:, request_options: nil)
        with_operation(service: "tools", operation: "delete", is_mutation: true, resource_id: tool_id) do
          http_delete("/dock/tools/#{tool_id}.json", request_options: request_options, operation: "DeleteTool")
          nil
        end
      end

      # Enable a tool (show it on the project dock)
      # @param tool_id [Integer] tool id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def enable(tool_id:, request_options: nil)
        with_operation(service: "tools", operation: "enable", is_mutation: true, resource_id: tool_id) do
          http_post("/recordings/#{tool_id}/position.json", request_options: request_options, operation: "EnableTool")
          nil
        end
      end

      # Reposition a tool on the project dock
      # @param tool_id [Integer] tool id ID
      # @param position [Integer] position
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def reposition(tool_id:, position:, request_options: nil)
        with_operation(service: "tools", operation: "reposition", is_mutation: true, resource_id: tool_id) do
          http_put("/recordings/#{tool_id}/position.json", body: compact_params(position: position), request_options: request_options, operation: "RepositionTool")
          nil
        end
      end

      # Disable a tool (hide it from the project dock)
      # @param tool_id [Integer] tool id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def disable(tool_id:, request_options: nil)
        with_operation(service: "tools", operation: "disable", is_mutation: true, resource_id: tool_id) do
          http_delete("/recordings/#{tool_id}/position.json", request_options: request_options, operation: "DisableTool")
          nil
        end
      end
    end
  end
end
