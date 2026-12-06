# frozen_string_literal: true

require "date"
require "time"

module Basecamp
  # Schedule entry bounds: a calendar date for an all-day entry, an instant
  # otherwise (SPEC.md section 10, Date/Time Fields; the OpenAPI's
  # +x-basecamp-date-or-date-time+).
  #
  # The service reads return the JSON as Basecamp sent it, so a bound
  # (+starts_at+, +ends_at+) is a String. Send it back as that String: a date
  # must stay a date, because BC3 reads an instant in the account's time zone,
  # so an all-day bound sent as a timestamp lands on another day west of UTC.
  # To read which form it is, parse it here.
  module FlexibleTime
    FULL_DATE = /\A\d{4}-\d{2}-\d{2}\z/
    # Every field is range-checked before parsing: Time.iso8601 rolls an
    # out-of-range day, hour or offset minute over into the next one.
    DATE_TIME = /\A(\d{4})-(\d{2})-(\d{2})[Tt]([01]\d|2[0-3]):[0-5]\d:([0-5]\d|60)(\.\d+)?([Zz]|[+-]([01]\d|2[0-3]):[0-5]\d)\z/
    private_constant :FULL_DATE, :DATE_TIME

    # Reads a schedule entry bound as a Date or a Time.
    #
    # An RFC 3339 full-date (+2026-06-01+) is a Date: a whole day on the
    # account's calendar. An all-day entry runs from the start of its
    # +starts_at+ day to the end of its +ends_at+ day, inclusive. An RFC 3339
    # date-time is a Time, with the offset it was written in.
    #
    # @param value [String]
    # @return [Date, Time]
    # @raise [ArgumentError] when the value is neither
    def self.parse(value)
      if value.is_a?(String) && FULL_DATE.match?(value)
        Date.strptime(value, "%Y-%m-%d", Date::GREGORIAN)
      elsif value.is_a?(String) && (match = DATE_TIME.match(value)) &&
            Date.valid_date?(match[1].to_i, match[2].to_i, match[3].to_i, Date::GREGORIAN)
        Time.iso8601(value)
      else
        raise ArgumentError, "not a date"
      end
    rescue ArgumentError, Date::Error
      raise ArgumentError, "Expected an RFC 3339 full-date (YYYY-MM-DD) or date-time, got #{value.inspect}"
    end
  end
end
