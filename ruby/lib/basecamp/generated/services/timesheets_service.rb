# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Timesheets operations
    #
    # @generated from OpenAPI spec
    class TimesheetsService < BaseService

      # Get timesheet for a specific project
      # @param project_id [Integer] project id ID
      # @param from [String, nil] from
      # @param to [String, nil] to
      # @param person_id [Integer, nil] person id
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def for_project(project_id:, from: nil, to: nil, person_id: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "timesheets", operation: "for_project", is_mutation: false, project_id: project_id) do
          params = compact_query_params(from: from, to: to, person_id: person_id, page: page)
          paginate("/projects/#{project_id}/timesheet.json", params: params, operation: "GetProjectTimesheet", max_items: max_items, request_options: request_options)
        end
      end

      # Get timesheet for a specific project
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param project_id [Integer] project id ID
      # @param from [String, nil] from
      # @param to [String, nil] to
      # @param person_id [Integer, nil] person id
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def for_project_page(project_id:, from: nil, to: nil, person_id: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "timesheets", operation: "for_project", is_mutation: false, project_id: project_id) do
          params = compact_query_params(from: from, to: to, person_id: person_id, page: page)
          read_page("/projects/#{project_id}/timesheet.json", params: params, operation: "GetProjectTimesheet", continuation: continuation, request_options: request_options)
        end
      end

      # Get timesheet for a specific recording
      # @param recording_id [Integer] recording id ID
      # @param from [String, nil] from
      # @param to [String, nil] to
      # @param person_id [Integer, nil] person id
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def for_recording(recording_id:, from: nil, to: nil, person_id: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "timesheets", operation: "for_recording", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(from: from, to: to, person_id: person_id, page: page)
          paginate("/recordings/#{recording_id}/timesheet.json", params: params, operation: "GetRecordingTimesheet", max_items: max_items, request_options: request_options)
        end
      end

      # Get timesheet for a specific recording
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param recording_id [Integer] recording id ID
      # @param from [String, nil] from
      # @param to [String, nil] to
      # @param person_id [Integer, nil] person id
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def for_recording_page(recording_id:, from: nil, to: nil, person_id: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "timesheets", operation: "for_recording", is_mutation: false, resource_id: recording_id) do
          params = compact_query_params(from: from, to: to, person_id: person_id, page: page)
          read_page("/recordings/#{recording_id}/timesheet.json", params: params, operation: "GetRecordingTimesheet", continuation: continuation, request_options: request_options)
        end
      end

      # Create a timesheet entry on a recording
      # @param recording_id [Integer] recording id ID
      # @param date [String] date (YYYY-MM-DD)
      # @param hours [String] hours
      # @param description [String, nil] description
      # @param person_id [Integer, nil] person id
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create(recording_id:, date:, hours:, description: nil, person_id: nil, request_options: nil)
        with_operation(service: "timesheets", operation: "create", is_mutation: true, resource_id: recording_id) do
          http_post("/recordings/#{recording_id}/timesheet/entries.json", body: compact_params(date: date, hours: hours, description: description, person_id: person_id), operation: "CreateTimesheetEntry", request_options: request_options).json(operation: "CreateTimesheetEntry")
        end
      end

      # Get account-wide timesheet report
      # @param from [String, nil] from
      # @param to [String, nil] to
      # @param person_id [Integer, nil] person id
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Array<Hash>] response data
      def report(from: nil, to: nil, person_id: nil, request_options: nil)
        with_operation(service: "timesheets", operation: "report", is_mutation: false) do
          http_get("/reports/timesheet.json", params: compact_query_params(from: from, to: to, person_id: person_id), operation: "GetTimesheetReport", request_options: request_options).json(operation: "GetTimesheetReport")
        end
      end

      # Get a single timesheet entry
      # @param entry_id [Integer] entry id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(entry_id:, request_options: nil)
        with_operation(service: "timesheets", operation: "get", is_mutation: false, resource_id: entry_id) do
          http_get("/timesheet_entries/#{entry_id}.json", operation: "GetTimesheetEntry", request_options: request_options).json(operation: "GetTimesheetEntry")
        end
      end

      # Update a timesheet entry
      # @param entry_id [Integer] entry id ID
      # @param date [String, nil] date (YYYY-MM-DD)
      # @param hours [String, nil] hours
      # @param description [String, nil] description
      # @param person_id [Integer, nil] person id
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update(entry_id:, date: nil, hours: nil, description: nil, person_id: nil, request_options: nil)
        with_operation(service: "timesheets", operation: "update", is_mutation: true, resource_id: entry_id) do
          http_put("/timesheet_entries/#{entry_id}.json", body: compact_params(date: date, hours: hours, description: description, person_id: person_id), operation: "UpdateTimesheetEntry", request_options: request_options).json(operation: "UpdateTimesheetEntry")
        end
      end

      # Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.
      # @param entry_id [Integer] entry id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def destroy(entry_id:, request_options: nil)
        with_operation(service: "timesheets", operation: "destroy", is_mutation: true, resource_id: entry_id) do
          http_delete("/timesheet_entries/#{entry_id}.json", request_options: request_options, operation: "DestroyTimesheetEntry")
          nil
        end
      end
    end
  end
end
