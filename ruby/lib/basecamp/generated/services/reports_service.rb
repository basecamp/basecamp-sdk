# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Reports operations
    #
    # @generated from OpenAPI spec
    class ReportsService < BaseService

      # Get the current user's own upcoming schedule: the same report as
      # @param window_starts_on [String] Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
      # @param window_ends_on [String] Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
      # @param time_zone [String, nil] IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_my_upcoming_schedule(window_starts_on:, window_ends_on:, time_zone: nil, request_options: nil)
        with_operation(service: "reports", operation: "get_my_upcoming_schedule", is_mutation: false) do
          http_get("/my/schedules/upcoming.json", params: compact_query_params(window_starts_on: window_starts_on, window_ends_on: window_ends_on, time_zone: time_zone), operation: "GetMyUpcomingSchedule", request_options: request_options).json(operation: "GetMyUpcomingSchedule")
        end
      end

      # Get account-wide activity feed (progress report)
      # @param date [String, nil] The day to read (YYYY-MM-DD). The feed serves one day per request and defaults to today, so step this back a day at a time to read history; `page` pages within the day. The server reads an unparseable date as today.
      # @param project_ids [Array, nil] Only events in these projects. When omitted, the server applies the project filter the caller last saved in the web's activity view, not "all projects". If none of the IDs is a project the caller can access, the response is empty and the server clears that saved filter, so send only IDs the API just returned. A saved "Starred projects" view makes the server ignore this list unless `filter=everything` is sent.
      # @param people_ids [Array, nil] Only events created by these people. When omitted, the server applies the people filter the caller last saved in the web's activity view, not "everyone". If none of the IDs is a person the caller can see, the response is empty and the server clears that saved filter, so send only IDs the API just returned.
      # @param filter [String, nil] The feed's mode: everything|people|projects|starred_projects. Overrides the mode of the caller's saved web activity view for this request only; nothing is saved. When omitted the saved mode applies, and a saved `starred_projects` mode limits the feed to the caller's starred projects and makes the server ignore `project_ids[]`. Send `everything` to read every project the caller can access, still narrowed by any ID list sent, and by the saved list for one omitted. Only `starred_projects` changes the result; the other three read alike. The server reads an unrecognised value as `everything`.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def progress(date: nil, project_ids: nil, people_ids: nil, filter: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "reports", operation: "progress", is_mutation: false) do
          params = compact_query_params(date: date, project_ids: project_ids, people_ids: people_ids, filter: filter, page: page)
          paginate("/reports/progress.json", params: params, operation: "GetProgressReport", max_items: max_items, request_options: request_options)
        end
      end

      # Get account-wide activity feed (progress report)
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param date [String, nil] The day to read (YYYY-MM-DD). The feed serves one day per request and defaults to today, so step this back a day at a time to read history; `page` pages within the day. The server reads an unparseable date as today.
      # @param project_ids [Array, nil] Only events in these projects. When omitted, the server applies the project filter the caller last saved in the web's activity view, not "all projects". If none of the IDs is a project the caller can access, the response is empty and the server clears that saved filter, so send only IDs the API just returned. A saved "Starred projects" view makes the server ignore this list unless `filter=everything` is sent.
      # @param people_ids [Array, nil] Only events created by these people. When omitted, the server applies the people filter the caller last saved in the web's activity view, not "everyone". If none of the IDs is a person the caller can see, the response is empty and the server clears that saved filter, so send only IDs the API just returned.
      # @param filter [String, nil] The feed's mode: everything|people|projects|starred_projects. Overrides the mode of the caller's saved web activity view for this request only; nothing is saved. When omitted the saved mode applies, and a saved `starred_projects` mode limits the feed to the caller's starred projects and makes the server ignore `project_ids[]`. Send `everything` to read every project the caller can access, still narrowed by any ID list sent, and by the saved list for one omitted. Only `starred_projects` changes the result; the other three read alike. The server reads an unrecognised value as `everything`.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def progress_page(date: nil, project_ids: nil, people_ids: nil, filter: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "reports", operation: "progress", is_mutation: false) do
          params = compact_query_params(date: date, project_ids: project_ids, people_ids: people_ids, filter: filter, page: page)
          read_page("/reports/progress.json", params: params, operation: "GetProgressReport", continuation: continuation, request_options: request_options)
        end
      end

      # Get upcoming schedule entries and assignable items within a date window.
      # @param window_starts_on [String] Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
      # @param window_ends_on [String] Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers 400 without it.
      # @param time_zone [String, nil] IANA zone name (`America/Los_Angeles`) whose midnights bound the window for timed entries and occurrences; UTC when absent or empty, 400 when unknown.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def upcoming(window_starts_on:, window_ends_on:, time_zone: nil, request_options: nil)
        with_operation(service: "reports", operation: "upcoming", is_mutation: false) do
          http_get("/reports/schedules/upcoming.json", params: compact_query_params(window_starts_on: window_starts_on, window_ends_on: window_ends_on, time_zone: time_zone), operation: "GetUpcomingSchedule", request_options: request_options).json(operation: "GetUpcomingSchedule")
        end
      end

      # Get todos assigned to a specific person
      # @param person_id [Integer] person id ID
      # @param group_by [String, nil] Group by "bucket" or "date"
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def assigned(person_id:, group_by: nil, request_options: nil)
        with_operation(service: "reports", operation: "assigned", is_mutation: false, resource_id: person_id) do
          http_get("/reports/todos/assigned/#{person_id}.json", params: compact_query_params(group_by: group_by), operation: "GetAssignedTodos", request_options: request_options).json(operation: "GetAssignedTodos")
        end
      end

      # Get one page of overdue todos grouped by lateness, latest first.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. This
      #   operation is not auto-paginated in any SDK, so a page is returned as
      #   asked for and later pages are not followed.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def overdue(page: nil, request_options: nil)
        with_operation(service: "reports", operation: "overdue", is_mutation: false) do
          http_get("/reports/todos/overdue.json", params: compact_query_params(page: page), operation: "GetOverdueTodos", request_options: request_options).json(operation: "GetOverdueTodos")
        end
      end

      # Get a person's activity timeline
      # @param person_id [Integer] person id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] wrapper fields merged with a ListEnumerator of the paginated items
      def person_progress(person_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated_wrapped(key: "events", service: "reports", operation: "person_progress", is_mutation: false, resource_id: person_id) do
          params = compact_query_params(page: page)
          paginate_wrapped("/reports/users/progress/#{person_id}.json", key: "events", params: params, operation: "GetPersonProgress", max_items: max_items, request_options: request_options)
        end
      end

      # Get a person's activity timeline
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param person_id [Integer] person id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] this response's wrapper fields merged with a Basecamp::Page of its "events"
      def person_progress_page(person_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "reports", operation: "person_progress", is_mutation: false, resource_id: person_id) do
          params = compact_query_params(page: page)
          read_page_wrapped("/reports/users/progress/#{person_id}.json", key: "events", params: params, operation: "GetPersonProgress", continuation: continuation, request_options: request_options)
        end
      end
    end
  end
end
