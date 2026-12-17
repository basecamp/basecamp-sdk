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
      # +Recording::Scheduled#upcoming_first_key+, reading calendar dates in
      # +time_zone+ (UTC when nil): elements whose +starts_at+ falls on a
      # calendar date before +window_starts_on+ sort after all that do not (a
      # bare date is its own calendar date); then +starts_at+ as an instant (a
      # bare date is the first instant of that date in the zone: local midnight,
      # or the end of the skipped hour where the zone skips midnight); then +id+
      # ascending; then position in the read (every schedule entry before every
      # occurrence, each in wire order). Nothing is deduplicated: every
      # occurrence of a repeating entry carries that entry's +id+, so an
      # element's identity is +id+ with +starts_at+, never +id+ alone.
      # +assignables+ are the read's own, in wire order.
      #
      # The zone is also sent on the read as +time_zone+, so bc3 bounds the
      # window at that zone's midnights; the response renders as without it, and
      # with no zone nothing is sent. A zone
      # other than +"UTC"+ is resolved with the +tzinfo+ gem, loaded only then:
      # the SDK does not depend on it, so an app passing a zone adds +tzinfo+ to
      # its Gemfile (Rails apps already have it).
      #
      # @param window_starts_on [String] first day of the window, YYYY-MM-DD
      # @param window_ends_on [String] last day of the window (the server judges it)
      # @param time_zone [String, nil] IANA zone name (+"America/Los_Angeles"+) to read calendar dates in and bound the window by; nil is UTC
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the generated read unchanged
      # @return [Hash] {"schedule_entries" => Array<Hash>, "assignables" => Array<Hash>}
      # @raise [UsageError] before any request, when +window_starts_on+ is not a YYYY-MM-DD calendar date, or
      #   +time_zone+ is not an IANA zone name +tzinfo+ can resolve (or +tzinfo+ is not installed)
      # @raise [ApiError] when an element's +starts_at+ or +id+ cannot be read
      def upcoming_merged(window_starts_on:, window_ends_on:, time_zone: nil, request_options: nil)
        window_start = merge_window_start(window_starts_on)
        zone = merge_zone(time_zone)
        merge_upcoming \
          upcoming(window_starts_on: window_starts_on, window_ends_on: window_ends_on, time_zone: time_zone,
            request_options: request_options),
          window_start, zone
      end

      # Merges the current person's upcoming schedule
      # (+GetMyUpcomingSchedule+) exactly as {#upcoming_merged} merges the
      # account's: same order (bc3's +Recording::Scheduled#upcoming_first_key+),
      # same identity (+id+ with +starts_at+), no dedupe, assignables untouched,
      # and the same optional +time_zone+, sent on the read.
      #
      # @param window_starts_on [String] first day of the window, YYYY-MM-DD
      # @param window_ends_on [String] last day of the window (the server judges it)
      # @param time_zone [String, nil] IANA zone name to read calendar dates in and bound the window by; nil is UTC
      # @param request_options [RequestOptions, nil] per-call options (SPEC §13), passed to the generated read unchanged
      # @return [Hash] {"schedule_entries" => Array<Hash>, "assignables" => Array<Hash>}
      # @raise [UsageError] before any request, when +window_starts_on+ is not a YYYY-MM-DD calendar date, or
      #   +time_zone+ is not an IANA zone name +tzinfo+ can resolve (or +tzinfo+ is not installed)
      # @raise [ApiError] when an element's +starts_at+ or +id+ cannot be read
      def my_upcoming_schedule_merged(window_starts_on:, window_ends_on:, time_zone: nil, request_options: nil)
        window_start = merge_window_start(window_starts_on)
        zone = merge_zone(time_zone)
        merge_upcoming \
          get_my_upcoming_schedule(window_starts_on: window_starts_on, window_ends_on: window_ends_on,
            time_zone: time_zone, request_options: request_options),
          window_start, zone
      end

      private

      # The window's first day as a Date, or a UsageError naming the value.
      def merge_window_start(value)
        date = begin
          Date.iso8601(value, Date::GREGORIAN) if value.is_a?(String) && value.match?(CALENDAR_DATE)
        rescue ArgumentError, EncodingError
          nil
        end

        date || raise(bad_window(value))
      end

      def bad_window(value)
        UsageError.new \
          "window_starts_on must be a YYYY-MM-DD calendar date, not #{ReadErrors.describe(value)}",
          hint: "The merge reads the window's first day to tell what started before it, " \
            "so it needs that day as a calendar date."
      end

      # The caller's zone as a TZInfo::Timezone, or nil for UTC, which needs no
      # tzinfo; anything that is not a zone name tzinfo resolves is a
      # UsageError, as is a zone given where tzinfo is not installed.
      def merge_zone(value)
        if value.nil? || value == "UTC"
          nil
        elsif value.is_a?(String) && !value.empty?
          load_tzinfo
          begin
            TZInfo::Timezone.get(value)
          rescue TZInfo::InvalidTimezoneIdentifier, EncodingError
            raise bad_zone(value)
          rescue TZInfo::DataSourceNotFound
            raise UsageError.new \
              "time_zone needs time zone data, and tzinfo found none on this system",
              hint: "Add the tzinfo-data gem to your Gemfile where the system has no zoneinfo database."
          end
        else
          raise bad_zone(value)
        end
      end

      # tzinfo 1.x loads too (Rails 5 pins it) but lacks Timezone#to_local, which
      # the zoned date reads; refuse it here, before the request, not mid-merge.
      def load_tzinfo
        require "tzinfo"
        TZInfo::Timezone.method_defined?(:to_local) \
          or raise UsageError.new("time_zone needs tzinfo 2.0 or later, and an older tzinfo is loaded", hint: TZINFO_HINT)
      rescue LoadError
        raise UsageError.new("time_zone needs the tzinfo gem, which is not installed", hint: TZINFO_HINT)
      end

      TZINFO_HINT = "Add tzinfo to your Gemfile (gem \"tzinfo\", \"~> 2.0\") to pass a time zone; " \
        "without one the merge reads dates in UTC."

      def bad_zone(value)
        UsageError.new \
          Security.truncate("time_zone must be an IANA time zone name, not #{ReadErrors.describe(value)}"),
          hint: "The merge reads calendar dates in this zone, so it needs a name such as \"America/Los_Angeles\"."
      end

      def merge_upcoming(body, window_start, zone)
        envelope = body.is_a?(Hash) ? body : raise(merge_decode_error("the upcoming schedule", body))
        entries = merge_array(envelope, "schedule_entries") + merge_array(envelope, "recurring_schedule_entry_occurrences")
        keyed = entries.each_with_index.map { |entry, position| [ merge_sort_key(entry, position, window_start, zone), entry ] }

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

      # bc3's upcoming_first_key, plus wire position so the order is total. A
      # bare date is its own calendar date and starts at its first instant in
      # the zone; a timestamp is the instant its offset names, on the calendar
      # date that instant falls on in the zone.
      def merge_sort_key(entry, position, window_start, zone)
        element = entry.is_a?(Hash) ? entry : raise(merge_decode_error("a schedule entry", entry))
        starts_at = merge_starts_at(element["starts_at"])
        id = element["id"].is_a?(Integer) ? element["id"] : raise(merge_decode_error("schedule entry id", element["id"]))
        date, instant = starts_at.is_a?(Date) \
          ? [ starts_at, zone_start_of_day(starts_at, zone) ]
          : [ zone_date(starts_at, zone), starts_at ]

        [ date < window_start ? 1 : 0, instant.to_r, id, position ]
      end

      # A bare date as a Date, a timestamp as the Time its offset names.
      # FlexibleTime is the SDK's strict reader of this field: it range-checks
      # every part before Time.iso8601 can roll one over, and refuses a
      # timestamp without an offset. Anything else is a decode failure, never
      # sorted as text.
      def merge_starts_at(value)
        FlexibleTime.parse(value)
      rescue ArgumentError
        # cause: nil keeps the parser's message, which quotes the whole value,
        # out of full_message: only the bounded message is reported.
        raise merge_decode_error("schedule entry starts_at", value), cause: nil
      end

      # The calendar date an instant falls on in the zone.
      def zone_date(time, zone)
        local = zone ? zone.to_local(time) : time.getutc
        Date.new(local.year, local.month, local.day, Date::GREGORIAN)
      end

      # The first instant of a calendar date in the zone, as Rails'
      # Date#in_time_zone reads it: local midnight; where midnight falls in a
      # fold, its earlier instant; where the zone skips midnight, the instant
      # the clock jumps (the first whose local date is that date or later).
      def zone_start_of_day(date, zone)
        midnight = Time.utc(date.year, date.month, date.day)
        if zone
          begin
            zone.local_to_utc(midnight, nil) { |periods| periods.max_by(&:observed_utc_offset) }
          rescue TZInfo::PeriodNotFound
            skipped_midnight(zone, midnight)
          end
        else
          midnight
        end
      end

      # The transition whose gap holds this local midnight: its wall clock
      # read under the offset before it is at or before midnight, and under
      # the offset after it, past midnight. A gap is at most a day (Samoa,
      # 2011), so two days either side holds it.
      def skipped_midnight(zone, midnight)
        wall = midnight.to_i
        transition = zone.transitions_up_to(midnight + (2 * 86_400), midnight - (2 * 86_400)).find do |t|
          t.at.value + t.previous_offset.observed_utc_offset <= wall && t.at.value + t.offset.observed_utc_offset > wall
        end
        Time.at(transition.at.value).utc
      end

      # The decode failure Ruby has for a response it cannot read: an ApiError,
      # non-retryable, since re-requesting cannot repair the body.
      def merge_decode_error(what, value)
        ApiError.new \
          Security.truncate("Failed to decode #{what} for the merged upcoming schedule: #{ReadErrors.describe(value)}"),
          retryable: false
      end
    end
  end
end
