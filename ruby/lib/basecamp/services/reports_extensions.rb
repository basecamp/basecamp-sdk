# frozen_string_literal: true

require "date"
require "time"

module Basecamp
  module Services
    # The upcoming schedule with its entries and recurring occurrences merged
    # into one list, prepended onto the generated {ReportsService} (see the
    # +on_load+ hook in +basecamp.rb+). SPEC section 18, "Merged Upcoming
    # Schedule".
    #
    # +upcoming+ and +get_my_upcoming_schedule+ answer three arrays —
    # +schedule_entries+ (entries without a recurrence),
    # +recurring_schedule_entry_occurrences+ (one element per occurrence of a
    # repeating entry in the window) and +assignables+ — each sorted on its own
    # by bc3. A caller reading only +schedule_entries+ loses every repeating
    # event; one concatenating the two gets a list out of start order. bc3's web
    # calendar answers them as one list
    # (+Recording::Scheduled#schedule_entries_and_occurrences+), and these
    # composites do the same.
    #
    # Each makes exactly the one generated read, with the caller's request
    # options untouched, so hooks see +upcoming+ or +get_my_upcoming_schedule+
    # under its own name (SPEC section 18 rule 3). A failed read is the
    # composite's error, unchanged.
    module ReportsExtensions
      # A calendar date, and nothing else: Date.iso8601 alone also admits the
      # basic (+20260601+), ordinal and week forms.
      CALENDAR_DATE = /\A\d{4}-\d{2}-\d{2}\z/

      # Merges the account's upcoming schedule (+GetUpcomingSchedule+) into one
      # list of entries and recurring occurrences.
      #
      # The merged +schedule_entries+ are sorted by bc3's upcoming-first key,
      # +Recording::Scheduled#upcoming_first_key+: elements whose +starts_at+
      # falls on a UTC calendar date before +window_starts_on+ sort after all
      # that do not; then +starts_at+ as an instant (a bare date is midnight
      # UTC that day); then +id+ ascending; then position in the read (every
      # schedule entry before every occurrence, each in wire order). Nothing is
      # deduplicated: every occurrence of a repeating entry carries that entry's
      # +id+, so an element's identity is +id+ with +starts_at+, never +id+
      # alone. +assignables+ are the read's own, in wire order.
      #
      # @param window_starts_on [String] first day of the window, YYYY-MM-DD
      # @param window_ends_on [String] last day of the window (the server judges it)
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the generated read unchanged
      # @return [Hash] {"schedule_entries" => Array<Hash>, "assignables" => Array<Hash>}
      # @raise [UsageError] before any request, when +window_starts_on+ is not a YYYY-MM-DD calendar date
      # @raise [ApiError] when an element's +starts_at+ or +id+ cannot be read
      def upcoming_merged(window_starts_on:, window_ends_on:, request_options: nil)
        window_start = merge_window_start(window_starts_on)
        merge_upcoming \
          upcoming(window_starts_on: window_starts_on, window_ends_on: window_ends_on, request_options: request_options),
          window_start
      end

      # Merges the current person's upcoming schedule
      # (+GetMyUpcomingSchedule+) exactly as {#upcoming_merged} merges the
      # account's: same order (bc3's +Recording::Scheduled#upcoming_first_key+),
      # same identity (+id+ with +starts_at+), no dedupe, assignables untouched.
      #
      # @param window_starts_on [String] first day of the window, YYYY-MM-DD
      # @param window_ends_on [String] last day of the window (the server judges it)
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the generated read unchanged
      # @return [Hash] {"schedule_entries" => Array<Hash>, "assignables" => Array<Hash>}
      # @raise [UsageError] before any request, when +window_starts_on+ is not a YYYY-MM-DD calendar date
      # @raise [ApiError] when an element's +starts_at+ or +id+ cannot be read
      def my_upcoming_schedule_merged(window_starts_on:, window_ends_on:, request_options: nil)
        window_start = merge_window_start(window_starts_on)
        merge_upcoming \
          get_my_upcoming_schedule(window_starts_on: window_starts_on, window_ends_on: window_ends_on,
            request_options: request_options),
          window_start
      end

      private

      # The window's first day as a Date, or a UsageError naming the value.
      def merge_window_start(value)
        date = begin
          Date.iso8601(value, Date::GREGORIAN) if value.is_a?(String) && value.match?(CALENDAR_DATE)
        rescue ArgumentError
          nil
        end

        date || raise(bad_window(value))
      end

      def bad_window(value)
        UsageError.new \
          "window_starts_on must be a YYYY-MM-DD calendar date, not #{MergeSafe.describe(value)}",
          hint: "The merge reads the window's first day to tell what started before it, " \
            "so it needs that day as a calendar date."
      end

      def merge_upcoming(body, window_start)
        envelope = body.is_a?(Hash) ? body : raise(merge_decode_error("the upcoming schedule", body))
        entries = merge_array(envelope, "schedule_entries") + merge_array(envelope, "recurring_schedule_entry_occurrences")
        keyed = entries.each_with_index.map { |entry, position| [ merge_sort_key(entry, position, window_start), entry ] }

        {
          "schedule_entries" => keyed.sort_by(&:first).map(&:last),
          "assignables" => merge_array(envelope, "assignables")
        }
      end

      # bc3 always renders all three arrays, so a missing or non-array one is a
      # body the SDK cannot read, as it is for the typed SDKs' decoders.
      def merge_array(envelope, key)
        value = envelope[key]
        value.is_a?(Array) ? value : raise(merge_decode_error(key, value))
      end

      # bc3's upcoming_first_key, plus wire position so the order is total.
      def merge_sort_key(entry, position, window_start)
        element = entry.is_a?(Hash) ? entry : raise(merge_decode_error("a schedule entry", entry))
        starts_at = merge_instant(element["starts_at"])
        id = element["id"].is_a?(Integer) ? element["id"] : raise(merge_decode_error("schedule entry id", element["id"]))

        [ starts_at.utc.to_date < window_start ? 1 : 0, starts_at.to_r, id, position ]
      end

      # A bare date is midnight UTC that day; a timestamp is the instant its
      # offset names. FlexibleTime is the SDK's strict reader of this field: it
      # range-checks every part before Time.iso8601 can roll one over, and
      # refuses a timestamp without an offset. Anything else is a decode
      # failure, never sorted as text.
      def merge_instant(value)
        bound = FlexibleTime.parse(value)
        bound.is_a?(Date) ? Time.utc(bound.year, bound.month, bound.day) : bound
      rescue ArgumentError
        raise merge_decode_error("schedule entry starts_at", value)
      end

      # The decode failure Ruby has for a response it cannot read: an ApiError,
      # non-retryable, since re-requesting cannot repair the body.
      def merge_decode_error(what, value)
        ApiError.new \
          Security.truncate("Failed to decode #{what} for the merged upcoming schedule: #{MergeSafe.describe(value)}"),
          retryable: false
      end
    end
  end
end
