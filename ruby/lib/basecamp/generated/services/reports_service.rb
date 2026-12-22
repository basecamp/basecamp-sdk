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
      # @param date [String, nil] The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today.
      # @param since [String, nil] The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`.
      # @param until [String, nil] The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday.
      # @param project_ids [Array, nil] Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
      # @param people_ids [Array, nil] Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
      # @param filter [String, nil] The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def progress(date: nil, since: nil, until: nil, project_ids: nil, people_ids: nil, filter: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "reports", operation: "progress", is_mutation: false) do
          params = compact_query_params(date: date, since: since, until: binding.local_variable_get(:until), project_ids: project_ids, people_ids: people_ids, filter: filter, page: page)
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
      # @param date [String, nil] The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today; `page` pages within the day. To read several days, send `since` instead. The server reads an unparseable date as today.
      # @param since [String, nil] The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both ends are included in full, from midnight to midnight UTC, and `page` pages across the whole range, newest events first. The range can span up to three months; to go further back, read one range at a time. The server answers 400 when `since` or `until` isn't a real date, when `since` is after `until`, when they're more than three months apart, or when either is sent with `date`.
      # @param until [String, nil] The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today; the server answers 400 when it's sent without `since`. New events go at the top of the feed, so while you page through a range that includes today, an event can move to the next page and show up twice: skip IDs you've already seen, or end the range yesterday.
      # @param project_ids [Array, nil] Only events in these projects. When omitted, events from every project the caller can access. Projects the caller can't access are left out, so if they can't access any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
      # @param people_ids [Array, nil] Only events created by these people. When omitted, events by everyone. People the caller can't see are left out, so if they can't see any of these the response is empty. A filter saved on the web's activity page has no effect on the API host, and a request there doesn't change it; JSON requests to the web's own host still apply it.
      # @param filter [String, nil] The mode of the web's activity page: everything|people|projects|starred_projects. It doesn't change which events come back: `starred_projects` doesn't limit the feed to starred projects, so send their IDs in `project_ids[]` instead. The server reads an unrecognised value as `everything`.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def progress_page(date: nil, since: nil, until: nil, project_ids: nil, people_ids: nil, filter: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "reports", operation: "progress", is_mutation: false) do
          params = compact_query_params(date: date, since: since, until: binding.local_variable_get(:until), project_ids: project_ids, people_ids: people_ids, filter: filter, page: page)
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
