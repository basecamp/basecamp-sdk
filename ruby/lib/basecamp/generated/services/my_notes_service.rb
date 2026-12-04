# frozen_string_literal: true

module Basecamp
  module Services
    # Service for MyNotes operations
    #
    # @generated from OpenAPI spec
    class MyNotesService < BaseService

      # Get the authenticated user's note — a per-person notebook singleton at
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_my_note(request_options: nil)
        with_operation(service: "mynotes", operation: "get_my_note", is_mutation: false) do
          http_get("/my/notes.json", operation: "GetMyNote", request_options: request_options).json(operation: "GetMyNote")
        end
      end

      # Replace the note's content, recording a new revision server-side.
      # @param note [Hash] The writable note payload — the wire body is the nested {note: {content}}
      #   envelope, the ProjectConstructionAttributes treatment.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_my_note(note:, request_options: nil)
        with_operation(service: "mynotes", operation: "update_my_note", is_mutation: true) do
          http_put("/my/notes.json", body: compact_params(note: note), operation: "UpdateMyNote", request_options: request_options).json(operation: "UpdateMyNote")
        end
      end
    end
  end
end
