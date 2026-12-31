# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Recordings operations
    #
    # @generated from OpenAPI spec
    class RecordingsService < BaseService

      # Get the state of a move or copy started by MoveRecording or CopyRecording.
      # @param filing_id [Integer] filing id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_filing(filing_id:, request_options: nil)
        with_operation(service: "recordings", operation: "get_filing", is_mutation: false, resource_id: filing_id) do
          http_get("/filings/#{filing_id}.json", operation: "GetFiling", request_options: request_options).json(operation: "GetFiling")
        end
      end

      # List recordings of a given type across projects
      # @param type [String] Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault
      # @param bucket [String, nil] bucket
      # @param status [String, nil] active|archived|trashed
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list(type:, bucket: nil, status: nil, sort: nil, direction: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "recordings", operation: "list", is_mutation: false) do
          params = compact_query_params(type: type, bucket: bucket, status: status, sort: sort, direction: direction, page: page)
          paginate("/projects/recordings.json", params: params, operation: "ListRecordings", max_items: max_items, request_options: request_options)
        end
      end

      # List recordings of a given type across projects
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # type may be nil when a continuation is given: it carries the query.
      # @param type [String, nil] Comment|Document|Door|Kanban::Card|Kanban::Step|Message|Question::Answer|Schedule::Entry|Todo|Todolist|Upload|Vault
      # @param bucket [String, nil] bucket
      # @param status [String, nil] active|archived|trashed
      # @param sort [String, nil] created_at|updated_at
      # @param direction [String, nil] asc|desc
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_page(type: nil, bucket: nil, status: nil, sort: nil, direction: nil, page: nil, continuation: nil, request_options: nil)
        if type.nil? && continuation.to_s.empty?
          raise Basecamp::UsageError.new("type is required unless a continuation is given")
        end
        with_operation(service: "recordings", operation: "list", is_mutation: false) do
          params = compact_query_params(type: type, bucket: bucket, status: status, sort: sort, direction: direction, page: page)
          read_page("/projects/recordings.json", params: params, operation: "ListRecordings", continuation: continuation, request_options: request_options)
        end
      end

      # Get any recording by its id, without knowing its type.
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(recording_id:, request_options: nil)
        with_operation(service: "recordings", operation: "get", is_mutation: false, resource_id: recording_id) do
          http_get("/recordings/#{recording_id}.json", operation: "GetRecording", request_options: request_options).json(operation: "GetRecording")
        end
      end

      # List the recordings that link to a recording, newest first, up to 20.
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def list_backlinks(recording_id:, request_options: nil)
        with_operation(service: "recordings", operation: "list_backlinks", is_mutation: false, resource_id: recording_id) do
          http_get("/recordings/#{recording_id}/backlinks.json", operation: "ListBacklinks", request_options: request_options).json(operation: "ListBacklinks")
        end
      end

      # Start copying a recording into another project; poll GetFiling for the result.
      # @param recording_id [Integer] recording id ID
      # @param filing_destination_id [Integer, nil] The container to copy into, chosen as for MoveRecording's
      #   filing_destination_id: a container of the kind the recording sits in now,
      #   such as a to-do list, in this project or another, for a to-do. For a dock
      #   tool, the destination project's dock. Give this or destination_project_id.
      # @param destination_project_id [Integer, nil] The project to copy a dock tool to. Applies to tools only, and wins over
      #   filing_destination_id when a request for a tool gives both.
      # @param parent_id [Integer, nil] When copying into a vault, a folder inside it to put the copy in.
      # @param include_comments [Boolean, nil] Copy the recording's comments too. Defaults to false.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def copy(recording_id:, filing_destination_id: nil, destination_project_id: nil, parent_id: nil, include_comments: nil, request_options: nil)
        with_operation(service: "recordings", operation: "copy", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/copies.json", body: compact_params(filing_destination_id: filing_destination_id, destination_project_id: destination_project_id, parent_id: parent_id, include_comments: include_comments), operation: "CopyRecording", request_options: request_options).json(operation: "CopyRecording")
        end
      end

      # Move a document, upload or vault into another vault in its project, or reorder it in its own vault.
      # @param recording_id [Integer] recording id ID
      # @param parent_id [Integer] The destination vault. The recording's current vault keeps it where it is
      #   and changes only its position.
      # @param position [Integer, nil] 1-indexed position within the destination vault. Defaults to 1 (first); a
      #   position past the end places it last.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def move_to_vault(recording_id:, parent_id:, position: nil, request_options: nil)
        with_operation(service: "recordings", operation: "move_to_vault", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/filing.json", body: compact_params(parent_id: parent_id, position: position), request_options: request_options, operation: "MoveRecordingToVault")
          nil
        end
      end

      # Start moving a recording into another project; poll GetFiling for the result.
      # @param recording_id [Integer] recording id ID
      # @param filing_destination_id [Integer, nil] The container to move into, of the kind the recording sits in now: a card
      #   table for a card, a message board for a message, a vault for a document,
      #   upload, cloud file, Google document or folder, a schedule for a schedule
      #   entry, a questionnaire for a check-in question, a question, in this project
      #   or another, for a check-in answer, an inbox for an email forward, a to-do
      #   set for a to-do list, and a to-do list, in this project or another, for a
      #   to-do or to-do list group. For a dock tool, the
      #   destination project's dock. Give this or destination_project_id.
      # @param destination_project_id [Integer, nil] The project to move a dock tool to. Applies to tools only, and wins over
      #   filing_destination_id when a request for a tool gives both.
      # @param parent_id [Integer, nil] When moving into a vault, a folder inside it to put the recording in.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def move(recording_id:, filing_destination_id: nil, destination_project_id: nil, parent_id: nil, request_options: nil)
        with_operation(service: "recordings", operation: "move", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/moves.json", body: compact_params(filing_destination_id: filing_destination_id, destination_project_id: destination_project_id, parent_id: parent_id), operation: "MoveRecording", request_options: request_options).json(operation: "MoveRecording")
        end
      end

      # Put a recording's card in the spotlight area on its project or template home page.
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def spotlight(recording_id:, request_options: nil)
        with_operation(service: "recordings", operation: "spotlight", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/spotlight.json", operation: "SpotlightRecording", request_options: request_options).json(operation: "SpotlightRecording")
        end
      end

      # Remove a recording from the spotlight area.
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def unspotlight(recording_id:, request_options: nil)
        with_operation(service: "recordings", operation: "unspotlight", is_mutation: true, resource_id: recording_id) do
          http_delete("/recordings/#{recording_id}/spotlight.json", request_options: request_options, operation: "UnspotlightRecording")
          nil
        end
      end

      # Unarchive a recording (restore to active status)
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def unarchive(recording_id:, request_options: nil)
        with_operation(service: "recordings", operation: "unarchive", is_mutation: true, resource_id: recording_id) do
          http_put("/recordings/#{recording_id}/status/active.json", request_options: request_options, operation: "UnarchiveRecording")
          nil
        end
      end

      # Archive a recording; bc3 answers 403 for types it never lets be archived, timesheet entries among them
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def archive(recording_id:, request_options: nil)
        with_operation(service: "recordings", operation: "archive", is_mutation: true, resource_id: recording_id) do
          http_put("/recordings/#{recording_id}/status/archived.json", request_options: request_options, operation: "ArchiveRecording")
          nil
        end
      end

      # Trash a recording; bc3 answers 403 for types it never lets be trashed, timesheet entries among them (DestroyTimesheetEntry removes those, permanently)
      # @param recording_id [Integer] recording id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def trash(recording_id:, request_options: nil)
        with_operation(service: "recordings", operation: "trash", is_mutation: true, resource_id: recording_id) do
          http_put("/recordings/#{recording_id}/status/trashed.json", request_options: request_options, operation: "TrashRecording")
          nil
        end
      end
    end
  end
end
