# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Schedules operations
    #
    # @generated from OpenAPI spec
    class SchedulesService < BaseService

      # Get a single schedule entry by id.
      # @param entry_id [Integer] entry id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_entry(entry_id:, request_options: nil)
        with_operation(service: "schedules", operation: "get_entry", is_mutation: false, resource_id: entry_id) do
          http_get("/schedule_entries/#{entry_id}.json", operation: "GetScheduleEntry", request_options: request_options).json(operation: "GetScheduleEntry")
        end
      end

      # Replace a schedule entry with a new complete representation.
      # @param entry_id [Integer] entry id ID
      # @param summary [String, nil] summary
      # @param starts_at [String] The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
      #   full timestamp otherwise. Same rule as CreateScheduleEntry: send it
      #   verbatim, never parsed and re-rendered.
      # @param ends_at [String] The entry's end. See starts_at for the date-vs-timestamp rule.
      # @param description [String, nil] description
      # @param participant_ids [Array, nil] Replaces the entry's participants.
      #
      #   Omitting this member preserves the current participants; sending an empty
      #   array clears them. That guarantee is BC3-side and recent: until
      #   basecamp/bc3#12425, `Schedules::EntriesController#update` called
      #   `replace_participants` unconditionally, so any update omitting the key —
      #   including the shape in BC3's own "Update a schedule entry" doc example —
      #   silently removed every participant and notified each one. The controller
      #   now guards on the request actually addressing participants.
      # @param all_day [Boolean, nil] Whether the entry occupies whole days rather than a time range.
      #
      #   Omitting it keeps it. `schedule_entries.all_day` is NOT NULL with a
      #   `false` default, and the SDK's replace sends an unset one as false, which
      #   turns an all-day entry into a midnight-to-midnight timed one.
      #
      #   Sending an explicit null is worse than omitting it: the column rejects
      #   NULL, so BC3 raises rather than falling back to the default. The same is
      #   true of highlighted.
      # @param notify [Boolean, nil] notify
      # @param url [String, nil] The entry's join link — a video-call URL or similar, up to 2500
      #   characters, validated as a URL when present.
      #
      #   Omitting this member preserves the current join link; sending an empty
      #   string clears it. Read it back as `join_url`, never as `url`: the entry's
      #   `url` is its own Basecamp API URL, written by a partial that renders
      #   before this one, so BC3 emits the join link under a non-colliding key.
      #   Echoing the response's `url` into this member would write the API URL into
      #   the join link.
      # @param highlighted [Boolean, nil] Whether the entry is highlighted on the schedule.
      #
      #   Omitting this member preserves the current highlight; sending false
      #   removes it. Preserved on omission because until basecamp/bc3#12502 the
      #   field was writable but never returned, so no caller could resend it.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def replace_entry(entry_id:, starts_at:, ends_at:, summary: nil, description: nil, participant_ids: nil, all_day: nil, notify: nil, url: nil, highlighted: nil, request_options: nil)
        with_operation(service: "schedules", operation: "replace_entry", is_mutation: true, resource_id: entry_id) do
          http_put("/schedule_entries/#{entry_id}.json", body: explicit_clears(compact_params(summary: summary, starts_at: starts_at, ends_at: ends_at, description: description, participant_ids: participant_ids, all_day: all_day, notify: notify, url: url, highlighted: highlighted), clears: { summary: "", description: "", all_day: false }), operation: "ReplaceScheduleEntry", request_options: request_options).json(operation: "ReplaceScheduleEntry")
        end
      end

      # The partial sibling of {#replace_entry}: sends exactly the members given, with
      # no explicit clears and no member required. Same request, hooks and
      # operation. Private: the update and edit composites send their one PUT
      # through it (SPEC.md section 18, Explicit Clears).
      # @param entry_id [Integer] entry id ID
      # @param summary [String, nil] summary
      # @param starts_at [String, nil] The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
      #   full timestamp otherwise. Same rule as CreateScheduleEntry: send it
      #   verbatim, never parsed and re-rendered.
      # @param ends_at [String, nil] The entry's end. See starts_at for the date-vs-timestamp rule.
      # @param description [String, nil] description
      # @param participant_ids [Array, nil] Replaces the entry's participants.
      #
      #   Omitting this member preserves the current participants; sending an empty
      #   array clears them. That guarantee is BC3-side and recent: until
      #   basecamp/bc3#12425, `Schedules::EntriesController#update` called
      #   `replace_participants` unconditionally, so any update omitting the key —
      #   including the shape in BC3's own "Update a schedule entry" doc example —
      #   silently removed every participant and notified each one. The controller
      #   now guards on the request actually addressing participants.
      # @param all_day [Boolean, nil] Whether the entry occupies whole days rather than a time range.
      #
      #   Omitting it keeps it. `schedule_entries.all_day` is NOT NULL with a
      #   `false` default, and the SDK's replace sends an unset one as false, which
      #   turns an all-day entry into a midnight-to-midnight timed one.
      #
      #   Sending an explicit null is worse than omitting it: the column rejects
      #   NULL, so BC3 raises rather than falling back to the default. The same is
      #   true of highlighted.
      # @param notify [Boolean, nil] notify
      # @param url [String, nil] The entry's join link — a video-call URL or similar, up to 2500
      #   characters, validated as a URL when present.
      #
      #   Omitting this member preserves the current join link; sending an empty
      #   string clears it. Read it back as `join_url`, never as `url`: the entry's
      #   `url` is its own Basecamp API URL, written by a partial that renders
      #   before this one, so BC3 emits the join link under a non-colliding key.
      #   Echoing the response's `url` into this member would write the API URL into
      #   the join link.
      # @param highlighted [Boolean, nil] Whether the entry is highlighted on the schedule.
      #
      #   Omitting this member preserves the current highlight; sending false
      #   removes it. Preserved on omission because until basecamp/bc3#12502 the
      #   field was writable but never returned, so no caller could resend it.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      private def replace_entry_partial(entry_id:, summary: nil, starts_at: nil, ends_at: nil, description: nil, participant_ids: nil, all_day: nil, notify: nil, url: nil, highlighted: nil, request_options: nil)
        with_operation(service: "schedules", operation: "replace_entry", is_mutation: true, resource_id: entry_id) do
          http_put("/schedule_entries/#{entry_id}.json", body: compact_params(summary: summary, starts_at: starts_at, ends_at: ends_at, description: description, participant_ids: participant_ids, all_day: all_day, notify: notify, url: url, highlighted: highlighted), operation: "ReplaceScheduleEntry", request_options: request_options).json(operation: "ReplaceScheduleEntry")
        end
      end

      # Get a specific occurrence of a recurring schedule entry
      # @param entry_id [Integer] entry id ID
      # @param date [String] date ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_entry_occurrence(entry_id:, date:, request_options: nil)
        with_operation(service: "schedules", operation: "get_entry_occurrence", is_mutation: false, resource_id: entry_id) do
          http_get("/schedule_entries/#{entry_id}/occurrences/#{path_segment(date)}.json", operation: "GetScheduleEntryOccurrence", request_options: request_options).json(operation: "GetScheduleEntryOccurrence")
        end
      end

      # Change one date of a recurring schedule entry, or that date and every one after it; Basecamp clears what the request leaves out, so read the occurrence first, and use the returned entry, whose id can differ
      # @param entry_id [Integer] entry id ID
      # @param date [String] The date the occurrence falls on now, before the change.
      # @param summary [String, nil] Left out, it is cleared, and the entry reads back as "Untitled".
      # @param starts_at [String] The occurrence's new start, as a bare date for an all-day entry or a full
      #   timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim.
      # @param ends_at [String] The occurrence's new end. See starts_at for the date-vs-timestamp rule.
      # @param description [String, nil] Left out, it is cleared.
      # @param participant_ids [Array, nil] The people taking part. Left out, everyone is removed. They are subscribed
      #   to what the change applies to; with apply_edits_to_future they become its
      #   only subscribers.
      # @param all_day [Boolean, nil] Whether it occupies whole days rather than a time range. Left out, it is
      #   false.
      # @param url [String, nil] The join link, read back as `join_url`, never as `url`. Left out, it is
      #   cleared.
      # @param highlighted [Boolean, nil] Whether it is highlighted on the schedule. Left out, it is false.
      # @param apply_edits_to_future [Boolean, nil] Apply the change to every later occurrence too. Defaults to this one alone.
      #   Send recurrence_schedule with it, or the series stops recurring here.
      # @param recurrence_schedule [Hash, nil] The recurrence pattern a schedule entry is created with, or that a series
      #   takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
      #   only with apply_edits_to_future.
      #
      #   BC3 permits exactly these five keys
      #   (`Schedules::Entries::BaseController#base_schedule_entry_params`). The
      #   time of day, start date, duration and end date are derived from
      #   starts_at, ends_at and recurs_until; they appear only in the response.
      #
      #   BC3 discards an invalid pattern, or one with fewer than two occurrences
      #   before recurs_until, and still answers with success and a non-recurring
      #   entry. Check the response's recurrence_schedule.
      # @param recurs_until [String, nil] The date the recurrence ends, as `YYYY-MM-DD`. Used only with
      #   recurrence_schedule. Left out, the series recurs indefinitely, also when
      #   it had an end date before. (YYYY-MM-DD)
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def replace_entry_occurrence(entry_id:, date:, starts_at:, ends_at:, summary: nil, description: nil, participant_ids: nil, all_day: nil, url: nil, highlighted: nil, apply_edits_to_future: nil, recurrence_schedule: nil, recurs_until: nil, request_options: nil)
        with_operation(service: "schedules", operation: "replace_entry_occurrence", is_mutation: true, resource_id: entry_id) do
          http_put("/schedule_entries/#{entry_id}/occurrences/#{path_segment(date)}.json", body: compact_params(summary: summary, starts_at: starts_at, ends_at: ends_at, description: description, participant_ids: participant_ids, all_day: all_day, url: url, highlighted: highlighted, apply_edits_to_future: apply_edits_to_future, recurrence_schedule: recurrence_schedule, recurs_until: recurs_until), operation: "ReplaceScheduleEntryOccurrence", request_options: request_options).json(operation: "ReplaceScheduleEntryOccurrence")
        end
      end

      # Get a schedule
      # @param schedule_id [Integer] schedule id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get(schedule_id:, request_options: nil)
        with_operation(service: "schedules", operation: "get", is_mutation: false, resource_id: schedule_id) do
          http_get("/schedules/#{schedule_id}.json", operation: "GetSchedule", request_options: request_options).json(operation: "GetSchedule")
        end
      end

      # Update schedule settings
      # @param schedule_id [Integer] schedule id ID
      # @param include_due_assignments [Boolean] include due assignments
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_settings(schedule_id:, include_due_assignments:, request_options: nil)
        with_operation(service: "schedules", operation: "update_settings", is_mutation: true, resource_id: schedule_id) do
          http_put("/schedules/#{schedule_id}.json", body: compact_params(include_due_assignments: include_due_assignments), operation: "UpdateScheduleSettings", request_options: request_options).json(operation: "UpdateScheduleSettings")
        end
      end

      # List entries on a schedule
      # @param schedule_id [Integer] schedule id ID
      # @param status [String, nil] active|archived|trashed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_entries(schedule_id:, status: nil, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "schedules", operation: "list_entries", is_mutation: false, resource_id: schedule_id) do
          params = compact_query_params(status: status, page: page)
          paginate("/schedules/#{schedule_id}/entries.json", params: params, operation: "ListScheduleEntries", max_items: max_items, request_options: request_options)
        end
      end

      # List entries on a schedule
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param schedule_id [Integer] schedule id ID
      # @param status [String, nil] active|archived|trashed
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_entries_page(schedule_id:, status: nil, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "schedules", operation: "list_entries", is_mutation: false, resource_id: schedule_id) do
          params = compact_query_params(status: status, page: page)
          read_page("/schedules/#{schedule_id}/entries.json", params: params, operation: "ListScheduleEntries", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new schedule entry
      # @param schedule_id [Integer] schedule id ID
      # @param summary [String] summary
      # @param starts_at [String] The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
      #   full timestamp ("2026-06-01T09:00:00Z") otherwise — the same two forms the
      #   response renders, and the same two ReplaceScheduleEntry accepts.
      #
      #   Create and replace share one permit list:
      #   `Schedules::Entries::BaseController#base_schedule_entry_params` is what
      #   both `new_schedule_entry_params` and `update_schedule_entry_params` call,
      #   and Schedule::Entry does no format-specific parsing of either bound, so
      #   whatever one operation takes the other takes too.
      #
      #   Treat the value as opaque and send it verbatim. Parsing it into a
      #   date-time type and re-rendering rewrites an all-day entry's bounds into
      #   midnight timestamps, which is why every SDK models it as a string.
      # @param ends_at [String] The entry's end. See starts_at for the date-vs-timestamp rule.
      # @param description [String, nil] description
      # @param participant_ids [Array, nil] participant ids
      # @param all_day [Boolean, nil] all day
      # @param notify [Boolean, nil] notify
      # @param url [String, nil] The entry's join link — a video-call URL or similar, up to 2500
      #   characters, validated as a URL when present. A scheme-less value is
      #   normalized to `https://`.
      #
      #   Spell it `url` on the way in and read it back as `join_url`: the response
      #   key `url` is the entry's own Basecamp API URL, written by a partial that
      #   renders before this field, so BC3 emits the join link under a
      #   non-colliding name. Sending `join_url` instead is silently dropped by
      #   strong parameters — the create succeeds with no join link.
      #
      #   Accepted on create since long before it was documented:
      #   `Schedules::Entries::BaseController#base_schedule_entry_params` permits it
      #   and `new_schedule_entry_params` passes it through unchanged for API
      #   requests. Modeling it only on ReplaceScheduleEntry forced callers into a
      #   three-request read-modify-write for a field the create already took — and
      #   create is the notifying write, so participants learned about a video call
      #   before its link existed.
      # @param highlighted [Boolean, nil] Whether the entry is highlighted on the schedule. Defaults to false.
      #
      #   Do not send an explicit null: `schedule_entries.highlighted` is NOT NULL,
      #   so BC3 raises rather than falling back to the default. Omit it instead —
      #   every SDK's request compactor already drops unset members.
      # @param status [String, nil] Publication state at creation — `active|drafted`, defaulting to `active`
      #   for an API create.
      #
      #   A top-level parameter, not part of the entry's attributes: `status` is a
      #   Recording column, so `wrap_parameters` leaves it outside the
      #   `schedule_entry` envelope and `Recording::StatusParam#status_param` reads
      #   it directly. On create it accepts `drafted`, `active`, `archived` or
      #   `trashed` and raises `ActionController::BadRequest` — a 400, not a 422 —
      #   for anything else; the two documented values are the two worth sending.
      #
      #   Unlike messages and documents, schedule-entry drafts are not listed by
      #   GetMyDrafts.
      # @param subscriptions [Array, nil] subscriptions
      # @param visible_to_clients [Boolean, nil] visible to clients
      # @param recurrence_schedule [Hash, nil] The recurrence pattern a schedule entry is created with, or that a series
      #   takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
      #   only with apply_edits_to_future.
      #
      #   BC3 permits exactly these five keys
      #   (`Schedules::Entries::BaseController#base_schedule_entry_params`). The
      #   time of day, start date, duration and end date are derived from
      #   starts_at, ends_at and recurs_until; they appear only in the response.
      #
      #   BC3 discards an invalid pattern, or one with fewer than two occurrences
      #   before recurs_until, and still answers with success and a non-recurring
      #   entry. Check the response's recurrence_schedule.
      # @param recurs_until [String, nil] The date the recurrence ends, as `YYYY-MM-DD`. Omit it to
      #   recur indefinitely. A top-level parameter beside recurrence_schedule, not
      #   a member of it; it reads back as `recurrence_schedule.end_date`. (YYYY-MM-DD)
      # @param time_zone_name [String, nil] The time zone a recurring timed entry recurs in, so its occurrences keep
      #   their wall-clock time across daylight-saving changes. A Rails name
      #   ("Central Time (US & Canada)") or an IANA identifier ("America/Chicago"),
      #   which BC3 maps to the matching Rails zone. Defaults to the creator's
      #   time zone.
      #
      #   It anchors the recurrence, not the bounds: starts_at and ends_at are
      #   instants on an API request whatever this says, and the zone decides
      #   which local hour and minute recurrence_schedule repeats. BC3 clears it
      #   on an all-day entry, stores it with no effect the API shows on a timed
      #   one-off, and a name it doesn't recognize is dropped without
      #   an error, falling back to the default
      #   (`Schedule::Entry::Recurrable#time_zone_name=` through
      #   `TimeZoneIdentifier.normalize`, then
      #   `Schedules::EntriesController#new_schedule_entry`).
      #
      #   Permitted by `Schedules::Entries::BaseController#base_schedule_entry_params`
      #   but not yet in BC3's API docs, and not in the response: read the zone's
      #   effect back from recurrence_schedule.hour and minute.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_entry(schedule_id:, summary:, starts_at:, ends_at:, description: nil, participant_ids: nil, all_day: nil, notify: nil, url: nil, highlighted: nil, status: nil, subscriptions: nil, visible_to_clients: nil, recurrence_schedule: nil, recurs_until: nil, time_zone_name: nil, request_options: nil)
        with_operation(service: "schedules", operation: "create_entry", is_mutation: true, resource_id: schedule_id) do
          http_post("/schedules/#{schedule_id}/entries.json", body: compact_params(summary: summary, starts_at: starts_at, ends_at: ends_at, description: description, participant_ids: participant_ids, all_day: all_day, notify: notify, url: url, highlighted: highlighted, status: status, subscriptions: subscriptions, visible_to_clients: visible_to_clients, recurrence_schedule: recurrence_schedule, recurs_until: recurs_until, time_zone_name: time_zone_name), operation: "CreateScheduleEntry", request_options: request_options).json(operation: "CreateScheduleEntry")
        end
      end
    end
  end
end
