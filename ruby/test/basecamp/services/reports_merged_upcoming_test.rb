# frozen_string_literal: true

require "test_helper"

# Tests for the read-only merged-upcoming-schedule composites,
# `reports.upcoming_merged` and `reports.my_upcoming_schedule_merged` (SPEC
# section 18, "Merged Upcoming Schedule"). The conformance fixture
# (conformance/tests/upcoming_schedule_merged.json) pins the order, the one
# request and the refusals; what lives here is what a case cannot reach: each
# key of the sort on its own, the request options pass-through, and the
# decode failures.
class ReportsMergedUpcomingTest < Minitest::Test
  include TestHelper

  WINDOW = { window_starts_on: "2026-06-01", window_ends_on: "2026-06-30" }.freeze
  UPCOMING_URL = "#{BASE_URL}/12345/reports/schedules/upcoming.json".freeze
  MY_UPCOMING_URL = "#{BASE_URL}/12345/my/schedules/upcoming.json".freeze

  def setup
    @account = create_account_client(account_id: "12345")
  end

  PARENT = { "id" => 2, "title" => "Schedule" }.freeze

  def element(id, starts_at, comments_count)
    { "id" => id, "starts_at" => starts_at, "comments_count" => comments_count, "parent" => PARENT }
  end

  # The conformance fixture's first case, reduced to the keys the merge reads.
  def fixture_body
    {
      "schedule_entries" => [
        element(100, "2026-05-30T09:00:00.000Z", 1),
        element(50, "2026-05-31", 2),
        element(60, "2026-06-01", 3),
        element(300, "2026-06-03T10:00:00.000Z", 4),
        element(200, "2026-06-10", 5)
      ],
      "recurring_schedule_entry_occurrences" => [
        element(700, "2026-05-31T23:00:00.000-02:00", 10),
        element(500, "2026-06-02T15:00:00.000Z", 6),
        element(250, "2026-06-03T11:00:00.000+02:00", 7),
        element(500, "2026-06-09T15:00:00.000Z", 8),
        element(150, "2026-06-10T00:00:00.000Z", 9)
      ],
      "assignables" => [ { "id" => 9002 }, { "id" => 9001 } ]
    }
  end

  EMPTY_ENVELOPE = { "schedule_entries" => [], "recurring_schedule_entry_occurrences" => [], "assignables" => [] }.freeze

  # bc3 renders all three arrays every time; a test names only the ones it
  # fills, or overrides one to break it. A zone the composite is given goes on
  # the read as time_zone, so the stub matches it exactly.
  def stub_upcoming(body, url: UPCOMING_URL, time_zone: nil)
    stub_request(:get, url)
      .with(query: time_zone ? WINDOW.merge(time_zone: time_zone) : WINDOW)
      .to_return(status: 200, body: EMPTY_ENVELOPE.merge(body).to_json, headers: { "Content-Type" => "application/json" })
  end

  def order(result)
    result["schedule_entries"].map { |entry| "#{entry["id"]}/#{entry["comments_count"]}" }.join(",")
  end

  def merged(body)
    stub_upcoming(body)
    @account.reports.upcoming_merged(**WINDOW)
  end

  def test_merges_both_entry_arrays_in_upcoming_first_order
    stub = stub_upcoming(fixture_body)

    result = @account.reports.upcoming_merged(**WINDOW)

    assert_requested stub, times: 1
    assert_equal %w[assignables schedule_entries], result.keys.sort
    assert_equal "60/3,700/10,500/6,250/7,300/4,500/8,150/9,200/5,100/1,50/2", order(result)
    assert_equal [ 9002, 9001 ], result["assignables"].map { |a| a["id"] }
  end

  def test_my_upcoming_schedule_merges_the_same_way_and_keeps_every_occurrence
    body = {
      "schedule_entries" => [],
      "recurring_schedule_entry_occurrences" => [
        element(800, "2026-06-11T08:00:00.000Z", 2),
        element(800, "2026-06-04T08:00:00.000Z", 1)
      ],
      "assignables" => []
    }
    stub = stub_upcoming(body, url: MY_UPCOMING_URL)

    result = @account.reports.my_upcoming_schedule_merged(**WINDOW)

    assert_requested stub, times: 1
    assert_equal "800/1,800/2", order(result)
    assert_equal [], result["assignables"]
  end

  def test_an_element_is_the_decoded_hash_itself
    body = fixture_body
    result = merged(body)

    entry = result["schedule_entries"].find { |e| e["comments_count"] == 3 }
    assert_equal({ "id" => 60, "starts_at" => "2026-06-01", "comments_count" => 3, "parent" => PARENT }, entry)
  end

  # Key 1 alone: an element whose UTC date is before the window sorts last,
  # even though its instant is the earliest.
  def test_started_before_the_window_sorts_after_everything_that_did_not
    result = merged("schedule_entries" => [ element(1, "2026-05-31T23:59:59Z", 1), element(2, "2026-06-20", 2) ])

    assert_equal "2/2,1/1", order(result)
  end

  # Key 1 reads the UTC date of the instant: 23:00 at -02:00 is 01:00 UTC on
  # the window's first day, so it has not started before the window.
  def test_the_before_window_test_reads_the_utc_date_of_an_offset_timestamp
    result = merged("schedule_entries" => [
      element(1, "2026-06-01T00:30:00+02:00", 1), # 2026-05-31T22:30Z, before
      element(2, "2026-05-31T23:00:00-02:00", 2)  # 2026-06-01T01:00Z, in
    ])

    assert_equal "2/2,1/1", order(result)
  end

  # Key 2 compares instants, never text: as text 11:00+02:00 sorts after
  # 10:00Z, as instants it is 09:00Z and sorts first.
  def test_starts_at_compares_as_an_instant
    result = merged("schedule_entries" => [
      element(1, "2026-06-03T10:00:00.000Z", 1),
      element(2, "2026-06-03T11:00:00.000+02:00", 2)
    ])

    assert_equal "2/2,1/1", order(result)
  end

  # A bare date is midnight UTC that day, so it ties a midnight-UTC timestamp
  # and falls to key 3.
  def test_a_bare_date_is_midnight_utc_and_ties_fall_to_id
    result = merged(
      "schedule_entries" => [ element(200, "2026-06-10", 1) ],
      "recurring_schedule_entry_occurrences" => [ element(150, "2026-06-10T00:00:00.000Z", 2) ]
    )

    assert_equal "150/2,200/1", order(result)
  end

  # Key 4: equal start and id keep wire position, entries before occurrences.
  def test_full_ties_keep_wire_position_entries_first
    result = merged(
      "schedule_entries" => [ element(9, "2026-06-05", 1), element(9, "2026-06-05", 2) ],
      "recurring_schedule_entry_occurrences" => [ element(9, "2026-06-05T00:00:00Z", 3), element(9, "2026-06-05", 4) ]
    )

    assert_equal "9/1,9/2,9/3,9/4", order(result)
  end

  def test_a_missing_or_non_array_envelope_member_is_a_decode_error
    %w[schedule_entries recurring_schedule_entry_occurrences assignables].each do |key|
      [ nil, {} ].each do |bad|
        stub_upcoming({ key => bad })
        error = assert_raises(Basecamp::ApiError, "#{key}: #{bad.inspect}") { @account.reports.upcoming_merged(**WINDOW) }
        assert_equal "api_error", error.code
      end
    end
  end

  def test_empty_arrays_merge_as_empty
    result = merged({})

    assert_equal [], result["schedule_entries"]
    assert_equal [], result["assignables"]
  end

  def test_a_bad_window_start_is_a_usage_error_before_any_request
    [ "June 1, 2026", "2026-02-30", "1500-02-29", "20260601", "2026-06-01T00:00:00Z", " 2026-06-01", "", nil,
      Date.new(2026, 6, 1), "2026-06-01".encode("UTF-16LE") ].each do |bad|
      %i[upcoming_merged my_upcoming_schedule_merged].each do |method|
        error = assert_raises(Basecamp::UsageError, "#{method}(#{bad.inspect})") do
          @account.reports.public_send(method, window_starts_on: bad, window_ends_on: "2026-06-30")
        end
        assert_equal "usage", error.code
      end
    end

    assert_not_requested :any, /.*/
  end

  # window_ends_on is the server's to judge.
  def test_the_window_end_is_passed_through_unjudged
    stub = stub_request(:get, UPCOMING_URL)
      .with(query: { window_starts_on: "2026-06-01", window_ends_on: "whenever" })
      .to_return(status: 200, body: EMPTY_ENVELOPE.to_json, headers: { "Content-Type" => "application/json" })

    @account.reports.upcoming_merged(window_starts_on: "2026-06-01", window_ends_on: "whenever")

    assert_requested stub, times: 1
  end

  def test_the_reads_error_is_the_composites_error
    stub = stub_request(:get, UPCOMING_URL).with(query: WINDOW)
      .to_return(status: 404, body: { error: "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::NotFoundError) { @account.reports.upcoming_merged(**WINDOW) }

    assert_equal "not_found", error.code
    assert_requested stub, times: 1
  end

  def test_request_options_reach_the_generated_read
    options = Basecamp::RequestOptions.new(headers: { "X-Request-Tag" => "merged" })
    %i[upcoming_merged my_upcoming_schedule_merged].each do |method|
      url = method == :upcoming_merged ? UPCOMING_URL : MY_UPCOMING_URL
      stub = stub_request(:get, url)
        .with(query: WINDOW, headers: { "X-Request-Tag" => "merged" })
        .to_return(status: 200, body: EMPTY_ENVELOPE.to_json, headers: { "Content-Type" => "application/json" })

      @account.reports.public_send(method, **WINDOW, request_options: options)

      assert_requested stub, times: 1
    end
  end

  # Hooks see the generated operation under its own name, and nothing else.
  def test_hooks_see_only_the_generated_read
    seen = []
    hooks = Class.new(Basecamp::NoopHooks) do
      define_method(:on_operation_start) { |info| seen << info.operation }
    end.new
    account = create_client(hooks: hooks).for_account("12345")
    stub_upcoming({})

    account.reports.upcoming_merged(**WINDOW)

    assert_equal [ "upcoming" ], seen
  end

  # The conformance case "upcoming-merged-time-zone", reduced to the keys the
  # merge reads. Under America/Los_Angeles (UTC-7 in June) 03:00Z and 06:59Z on
  # June 1 fall on May 31 local and started before the window; all-day June 1
  # starts at 07:00Z, before 07:30Z; all-day June 2 ties 2026-06-02T07:00Z and
  # falls to id.
  def time_zone_body
    {
      "schedule_entries" => [
        element(10, "2026-06-01", 1),
        element(11, "2026-06-01T07:30:00.000Z", 2),
        element(12, "2026-06-01T03:00:00.000Z", 3),
        element(4, "2026-06-02T07:00:00.000Z", 4),
        element(5, "2026-06-02", 5)
      ],
      "recurring_schedule_entry_occurrences" => [ element(13, "2026-06-01T06:59:00.000Z", 6) ]
    }
  end

  def test_a_time_zone_keys_started_before_and_all_day_midnight_in_that_zone
    stub = stub_upcoming(time_zone_body, time_zone: "America/Los_Angeles")

    result = @account.reports.upcoming_merged(**WINDOW, time_zone: "America/Los_Angeles")

    assert_requested stub, times: 1
    assert_equal "10/1,11/2,4/4,5/5,12/3,13/6", order(result)
  end

  # 1582-10-10 falls in the Julian reform gap Date.new skips by default; the
  # zone's calendar date is proleptic Gregorian, like the window's.
  def test_a_zone_date_is_proleptic_gregorian
    stub_upcoming({ "schedule_entries" => [ element(1, "1582-10-10T12:00:00Z", 1), element(2, "2026-06-02", 2) ] }, time_zone: "UTC")

    result = @account.reports.upcoming_merged(**WINDOW, time_zone: "UTC")

    assert_equal "2/2,1/1", order(result)
  end

  def test_without_a_time_zone_the_same_body_keys_in_utc
    assert_equal "10/1,12/3,13/6,11/2,5/5,4/4", order(merged(time_zone_body))

    stub_upcoming(time_zone_body, time_zone: "UTC")
    assert_equal "10/1,12/3,13/6,11/2,5/5,4/4", order(@account.reports.upcoming_merged(**WINDOW, time_zone: "UTC"))
  end

  def test_my_upcoming_schedule_takes_the_time_zone_too
    stub = stub_upcoming(time_zone_body, url: MY_UPCOMING_URL, time_zone: "America/Los_Angeles")

    result = @account.reports.my_upcoming_schedule_merged(**WINDOW, time_zone: "America/Los_Angeles")

    assert_requested stub, times: 1
    assert_equal "10/1,11/2,4/4,5/5,12/3,13/6", order(result)
  end

  # The zone also goes on the read as time_zone, so bc3 bounds the window at
  # its midnights; without one the read sends the window and nothing else.
  def test_the_time_zone_is_sent_on_the_read
    %i[upcoming_merged my_upcoming_schedule_merged].each do |method|
      url = method == :upcoming_merged ? UPCOMING_URL : MY_UPCOMING_URL
      stub_request(:get, /#{Regexp.escape(url)}/)
        .to_return(status: 200, body: EMPTY_ENVELOPE.to_json, headers: { "Content-Type" => "application/json" })

      @account.reports.public_send(method, **WINDOW, time_zone: "America/Los_Angeles")
      @account.reports.public_send(method, **WINDOW)

      queries = []
      assert_requested(:get, /#{Regexp.escape(url)}/, times: 2) { |request| queries << URI.decode_www_form(request.uri.query).to_h }
      window = WINDOW.transform_keys(&:to_s)
      assert_equal [ window.merge("time_zone" => "America/Los_Angeles"), window ], queries
    end
  end

  def test_a_bad_time_zone_is_a_usage_error_before_any_request
    [ "Mars/Olympus_Mons", "", "america/nowhere", "../zoneinfo/UTC", "UTC\xFF".b, :UTC, 0 ].each do |bad|
      %i[upcoming_merged my_upcoming_schedule_merged].each do |method|
        error = assert_raises(Basecamp::UsageError, "#{method}(#{bad.inspect})") do
          @account.reports.public_send(method, **WINDOW, time_zone: bad)
        end
        assert_equal "usage", error.code
      end
    end

    assert_not_requested :any, /.*/
  end

  # Without tzinfo a zone cannot be read, so it is refused as usage, naming
  # the gem; nil and "UTC" never need it.
  def test_a_zone_without_tzinfo_installed_is_a_usage_error
    reports = @account.reports
    no_tzinfo = ->(name) { name == "tzinfo" ? raise(LoadError, "cannot load such file -- tzinfo") : super(name) }
    reports.singleton_class.send(:define_method, :require, &no_tzinfo)

    error = assert_raises(Basecamp::UsageError) { reports.upcoming_merged(**WINDOW, time_zone: "America/Los_Angeles") }
    assert_equal "usage", error.code
    assert_match(/tzinfo/, error.message)
    assert_not_requested :any, /.*/

    stub_upcoming({}, time_zone: "UTC")
    assert_equal [], reports.upcoming_merged(**WINDOW, time_zone: "UTC")["schedule_entries"]
  end

  # tzinfo 1.x (Rails 5) loads but has no Timezone#to_local: refused before
  # the request, not as a NoMethodError mid-merge.
  def test_a_zone_under_tzinfo_1_is_a_usage_error_before_any_request
    require "tzinfo"
    TZInfo::Timezone.singleton_class.send(:alias_method, :__method_defined_before_test, :method_defined?)
    TZInfo::Timezone.define_singleton_method(:method_defined?) { |name, *rest| name.to_sym != :to_local && __method_defined_before_test(name, *rest) }

    error = assert_raises(Basecamp::UsageError) { @account.reports.upcoming_merged(**WINDOW, time_zone: "America/Los_Angeles") }
    assert_match(/tzinfo 2\.0/, error.message)
    assert_not_requested :any, /.*/
  ensure
    TZInfo::Timezone.singleton_class.send(:alias_method, :method_defined?, :__method_defined_before_test)
    TZInfo::Timezone.singleton_class.send(:remove_method, :__method_defined_before_test)
  end

  # America/Santiago skips midnight on 2026-09-06 (24:00 Sep 5 -04 is 01:00
  # Sep 6 -03), so all-day Sep 6 starts at the first instant that exists on
  # it, 01:00 local, 04:00Z: after 03:30Z (23:30 Sep 5 local) and before 04:30Z.
  def test_a_bare_date_whose_midnight_the_zone_skips_starts_at_the_jump
    window = { window_starts_on: "2026-09-05", window_ends_on: "2026-09-30" }
    stub_request(:get, UPCOMING_URL).with(query: window.merge(time_zone: "America/Santiago")).to_return \
      status: 200,
      body: EMPTY_ENVELOPE.merge("schedule_entries" => [
        element(1, "2026-09-06T04:30:00Z", 1),
        element(2, "2026-09-06", 2),
        element(3, "2026-09-06T03:30:00Z", 3),
        element(4, "2026-09-06T04:00:00Z", 4)
      ]).to_json,
      headers: { "Content-Type" => "application/json" }

    result = @account.reports.upcoming_merged(**window, time_zone: "America/Santiago")

    assert_equal "3/3,2/2,4/4,1/1", order(result)
  end

  # Where clocks fall back over midnight, local midnight happens twice; the day
  # starts at the earlier one. America/Havana, 2012-11-04: 01:00 -04 back to
  # 00:00 -05, so midnight is 04:00Z and again 05:00Z.
  def test_a_bare_date_whose_midnight_the_zone_repeats_starts_at_the_first
    window = { window_starts_on: "2012-11-01", window_ends_on: "2012-11-30" }
    stub_request(:get, UPCOMING_URL).with(query: window.merge(time_zone: "America/Havana")).to_return \
      status: 200,
      body: EMPTY_ENVELOPE.merge("schedule_entries" => [
        element(1, "2012-11-04T04:30:00Z", 1),
        element(2, "2012-11-04", 2)
      ]).to_json,
      headers: { "Content-Type" => "application/json" }

    assert_equal "2/2,1/1", order(@account.reports.upcoming_merged(**window, time_zone: "America/Havana"))
  end

  def test_an_unreadable_starts_at_is_a_decode_error
    [ "next tuesday", "2026-06-03T10:00:00", "2026-13-01", "2026-02-30T10:00:00Z", "2026-06-03Z",
      " 2026-06-03T10:00:00Z", "2026-06-03T25:00:00Z", "", nil, 20_260_603 ].each do |bad|
      error = assert_raises(Basecamp::ApiError, bad.inspect) { merged("schedule_entries" => [ element(1, bad, 1) ]) }
      assert_equal "api_error", error.code
      assert_not error.retryable?
      assert_nil error.cause, "the parser's message quotes the whole value; full_message must not carry it"
    end
  end

  def test_a_non_integer_id_is_a_decode_error
    assert_raises(Basecamp::ApiError) { merged("schedule_entries" => [ element("1", "2026-06-03", 1) ]) }
  end
end
