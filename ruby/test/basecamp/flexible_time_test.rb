# frozen_string_literal: true

require "test_helper"

# Schedule entry bounds: a date for an all-day entry, an instant otherwise
# (SPEC.md section 10). The service reads keep the String; this reads its form.
class FlexibleTimeTest < Minitest::Test
  def test_a_full_date_reads_as_a_date
    bound = Basecamp::FlexibleTime.parse("2026-06-08")

    assert_instance_of Date, bound
    assert_equal Date.new(2026, 6, 8), bound
  end

  def test_a_date_time_reads_as_its_instant
    [ "2026-06-05T06:00:00Z", "2026-06-05T06:00:00.000Z", "2026-06-05T08:00:00+02:00" ].each do |text|
      bound = Basecamp::FlexibleTime.parse(text)

      assert_instance_of Time, bound, text
      assert_equal Time.utc(2026, 6, 5, 6), bound, text
    end
  end

  # RFC 3339 dates are proleptic Gregorian, so the Julian cutover is not a gap.
  def test_dates_are_proleptic_gregorian
    assert_equal Date.new(1582, 10, 10, Date::GREGORIAN), Basecamp::FlexibleTime.parse("1582-10-10")
    [ "1500-02-29", "1500-02-29T00:00:00Z" ].each do |text|
      assert_raises(ArgumentError, text) { Basecamp::FlexibleTime.parse(text) }
    end
  end

  def test_neither_form_is_an_error
    [ "", "next tuesday", "2026-02-30", "2026-06-05 06:00", "2026-06-05T06:00:00", "2026-06-05T25:00:00Z", "2026-02-30T06:00:00Z", "2026-06-05T24:00:00Z", "2026-06-05T06:60:00Z", "2026-06-05T08:00:00+02:60", "2026-06-05T08:00:00+24:00", nil, 20260608 ].each do |value|
      assert_raises(ArgumentError, value.inspect) { Basecamp::FlexibleTime.parse(value) }
    end
  end
end
