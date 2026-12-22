# frozen_string_literal: true

# Tests for the ReportsService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - Timesheet methods moved to TimesheetsService
# - assigned_todos renamed to assigned
# - assignable_people moved to PeopleService.list_assignable

require "test_helper"

class ReportsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_progress
    events = [
      { "id" => 1, "action" => "created", "recording_type" => "Todo" },
      { "id" => 2, "action" => "completed", "recording_type" => "Todo" }
    ]
    stub_get("/12345/reports/progress.json", response_body: events)

    result = @account.reports.progress.to_a

    assert_kind_of Array, result
    assert_equal 2, result.length
    assert_equal "created", result[0]["action"]
  end

  # The upcoming-schedule report renders BC3's reduced calendar partials
  # (app/views/api/schedules/calendar/), and its top-level key set is
  # schedule_entries / recurring_schedule_entry_occurrences / assignables.
  #
  # This test used to stub `{"entries" => [...]}` — not a key BC3 has ever sent
  # — and assert only that a Hash came back. Ruby is lenient, so it passed
  # against a contract that made Swift throw on every populated window (#635).
  # Reading the shared fixture keeps the body honest: it is validated against
  # the generated schema by `make check-fixture-coverage`.
  def test_progress_sends_date_and_filters_as_bc3_reads_them
    stub_request(:get, "https://3.basecampapi.com/12345/reports/progress.json")
      .with(query: {
        "date" => "2026-08-30",
        "project_ids" => %w[27 45144734],
        "people_ids" => %w[49285301],
        "filter" => "everything",
        "page" => "2"
      })
      .to_return(status: 200, body: [].to_json)

    @account.reports.progress(
      date: "2026-08-30",
      project_ids: [ 27, 45144734 ],
      people_ids: [ 49285301 ],
      filter: "everything",
      page: 2
    ).to_a

    assert_requested(:get, %r{/reports/progress\.json}) do |req|
      pairs = URI.decode_www_form(req.uri.query)
      assert_equal [ %w[project_ids[] 27], %w[project_ids[] 45144734] ], pairs.select { |k, _| k.start_with?("project_ids") }
      assert_equal [ %w[people_ids[] 49285301] ], pairs.select { |k, _| k.start_with?("people_ids") }
    end
  end

  # `until` is a Ruby keyword, so the generated body reads it through the
  # binding; a wrong read would drop it or send another value.
  def test_progress_sends_a_range_of_days
    queries = []
    stub_request(:get, %r{\Ahttps://3\.basecampapi\.com/12345/reports/progress\.json})
      .to_return { |request| queries << request.uri.query; { status: 200, body: [].to_json } }

    @account.reports.progress(since: "2026-08-01", until: "2026-08-30").to_a
    @account.reports.progress_page(since: "2026-08-01", until: "2026-08-30")
    @account.reports.progress(since: "2026-08-01").to_a

    assert_equal [ "since=2026-08-01&until=2026-08-30", "since=2026-08-01&until=2026-08-30", "since=2026-08-01" ], queries
  end

  def test_progress_sends_no_query_when_unfiltered
    stub_request(:get, "https://3.basecampapi.com/12345/reports/progress.json")
      .to_return(status: 200, body: [].to_json)

    @account.reports.progress(project_ids: [], people_ids: []).to_a

    assert_requested(:get, "https://3.basecampapi.com/12345/reports/progress.json") { |req| req.uri.query.nil? }
  end

  def test_upcoming
    upcoming = load_fixture("schedules/upcoming.json")
    stub_request(:get, "https://3.basecampapi.com/12345/reports/schedules/upcoming.json")
      .with(query: { window_starts_on: "2026-06-01", window_ends_on: "2026-06-30" })
      .to_return(status: 200, body: upcoming.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.reports.upcoming(window_starts_on: "2026-06-01", window_ends_on: "2026-06-30")

    assert_kind_of Hash, result
    assert_equal %w[schedule_entries recurring_schedule_entry_occurrences assignables].sort, result.keys.sort

    entry = result["schedule_entries"].first
    assert_equal "Team Meeting", entry["summary"]
    # Emitted only by the calendar partial, and the flag that separates the two
    # entry arrays.
    assert_not entry["recurring"]
    # Optional: a server without BC3 #14912 omits it.
    assert_equal true, entry["highlighted"]
    # id + name only: the calendar partial writes json.(recording.bucket, :id, :name).
    assert_equal %w[id name].sort, entry["bucket"].keys.sort
    # The schedule the entry is filed under, id + title: what tells apart the
    # entries of a project's two schedules.
    assert_equal({ "id" => 1069479338, "title" => "Schedule" }, entry["parent"])

    occurrence = result["recurring_schedule_entry_occurrences"].first
    assert occurrence["recurring"]
    assert occurrence["all_day"]
    assert_equal false, occurrence["highlighted"]
    assert_equal "2026-06-08", occurrence["starts_at"]

    todo, card = result["assignables"]
    # BC3 spells the item text `content`, never `title`.
    assert_equal "Ship the hardware", todo["content"]
    assert_not todo.key?("title")
    assert_equal "todo", todo["type"]
    assert_equal "Steve Marsh", todo.dig("completion", "creator", "name")
    # The partial's one conditional key: absent on an incomplete item.
    assert_not card.key?("completion")
    assert_nil card["starts_on"]
  end

  # Both bounds are required — BC3 reads them with params.require and answers a
  # bodiless 400 without them — so the generated method takes them as required
  # keywords rather than options.
  def test_upcoming_requires_both_window_bounds
    assert_raises(ArgumentError) { @account.reports.upcoming(window_starts_on: "2026-06-01") }
    assert_raises(ArgumentError) { @account.reports.upcoming }
  end

  def test_upcoming_empty_window
    upcoming = { "schedule_entries" => [], "recurring_schedule_entry_occurrences" => [], "assignables" => [] }
    stub_request(:get, "https://3.basecampapi.com/12345/reports/schedules/upcoming.json")
      .with(query: { window_starts_on: "2026-01-01", window_ends_on: "2026-01-31" })
      .to_return(status: 200, body: upcoming.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.reports.upcoming(window_starts_on: "2026-01-01", window_ends_on: "2026-01-31")

    assert_equal [], result["schedule_entries"]
    assert_equal [], result["assignables"]
  end

  def test_assigned
    response = {
      "person" => { "id" => 456, "name" => "Jane Doe" },
      "grouped_by" => "project",
      "todos" => [
        { "id" => 1, "content" => "Task for Jane" }
      ]
    }
    # This endpoint's path carries .json, as bc3 documents it.
    stub_request(:get, %r{https://3\.basecampapi\.com/12345/reports/todos/assigned/456\.json$})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.reports.assigned(person_id: 456)

    assert_kind_of Hash, result
    assert_equal "Jane Doe", result["person"]["name"]
    assert_equal "project", result["grouped_by"]
    assert_equal 1, result["todos"].length
    assert_equal "Task for Jane", result["todos"][0]["content"]
  end

  def test_assigned_with_group_by
    response = {
      "person" => { "id" => 456, "name" => "Jane Doe" },
      "grouped_by" => "date",
      "todos" => [
        { "id" => 1, "content" => "Task for Jane" }
      ]
    }
    stub_request(:get, "https://3.basecampapi.com/12345/reports/todos/assigned/456.json")
      .with(query: { group_by: "date" })
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.reports.assigned(person_id: 456, group_by: "date")

    assert_equal "date", result["grouped_by"]
  end

  def test_overdue
    response = {
      "overdue_todos" => [
        { "id" => 1, "content" => "Overdue task", "due_on" => "2024-01-01" }
      ]
    }
    stub_get("/12345/reports/todos/overdue.json", response_body: response)

    result = @account.reports.overdue

    assert_kind_of Hash, result
  end

  def test_overdue_page_selects_one_page_without_following_link
    groups = { "under_a_week_late" => [ { "id" => 16 } ], "over_a_week_late" => [],
               "over_a_month_late" => [], "over_three_months_late" => [] }
    page2 = stub_request(:get, "https://3.basecampapi.com/12345/reports/todos/overdue.json?page=2")
      .to_return(status: 200, body: groups.to_json, headers: {
        "Content-Type" => "application/json",
        "Link" => '<https://3.basecampapi.com/12345/reports/todos/overdue.json?page=3>; rel="next"'
      })

    result = @account.reports.overdue(page: 2)

    assert_requested page2, times: 1
    assert_equal 16, result["under_a_week_late"].first["id"]
  end

  def test_person_progress
    response = {
      "person" => { "id" => 456, "name" => "Jane Doe" },
      "events" => [
        { "id" => 1, "action" => "created" }
      ]
    }
    stub_request(:get, %r{https://3\.basecampapi\.com/12345/reports/users/progress/456\.json})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.reports.person_progress(person_id: 456)

    assert_kind_of Hash, result
    assert_equal "Jane Doe", result["person"]["name"]
  end

  def test_person_progress_multi_page_wrapped
    page1 = {
      "person" => { "id" => 456, "name" => "Jane Doe" },
      "events" => [
        { "id" => 1, "action" => "created" },
        { "id" => 2, "action" => "completed" }
      ]
    }
    page2 = {
      "person" => { "id" => 456, "name" => "Jane Doe" },
      "events" => [
        { "id" => 3, "action" => "updated" }
      ]
    }

    page2_url = "https://3.basecampapi.com/12345/reports/users/progress/456.json?page=2"

    stub_request(:get, %r{https://3\.basecampapi\.com/12345/reports/users/progress/456\.json$})
      .to_return(
        status: 200,
        body: page1.to_json,
        headers: {
          "Content-Type" => "application/json",
          "X-Total-Count" => "3",
          "Link" => "<#{page2_url}>; rel=\"next\""
        }
      )

    stub_request(:get, page2_url)
      .to_return(
        status: 200,
        body: page2.to_json,
        headers: { "Content-Type" => "application/json" }
      )

    result = @account.reports.person_progress(person_id: 456)

    # Wrapper field (person) preserved from page 1
    assert_equal "Jane Doe", result["person"]["name"]

    # Events accumulated across both pages via lazy Enumerator
    all_events = result["events"].to_a
    assert_equal 3, all_events.length
    assert_equal "created", all_events[0]["action"]
    assert_equal "completed", all_events[1]["action"]
    assert_equal "updated", all_events[2]["action"]
  end

  # Note: Timesheet methods (timesheet, project_timesheet, recording_timesheet) moved to TimesheetsService
  # Note: assignable_people moved to PeopleService.list_assignable

  # The current user's own upcoming schedule: the same three arrays, in the same
  # reduced calendar shapes, as upcoming.
  def test_get_my_upcoming_schedule
    stub_request(:get, "#{BASE_URL}/12345/my/schedules/upcoming.json")
      .with(query: { window_starts_on: "2026-06-01", window_ends_on: "2026-06-30" })
      .to_return(status: 200, body: load_fixture("schedules/upcoming.json").to_json, headers: { "Content-Type" => "application/json" })

    result = @account.reports.get_my_upcoming_schedule(window_starts_on: "2026-06-01", window_ends_on: "2026-06-30")

    assert_equal %w[assignables recurring_schedule_entry_occurrences schedule_entries], result.keys.sort
    assert_equal "Team Meeting", result["schedule_entries"].first["summary"]
    assert_equal "Ship the hardware", result["assignables"].first["content"]
  end

  # time_zone, when given, rides alongside the window on both reads.
  def test_upcoming_reads_send_time_zone
    window = { window_starts_on: "2026-06-01", window_ends_on: "2026-06-30" }
    body = load_fixture("schedules/upcoming.json").to_json
    my = stub_request(:get, "#{BASE_URL}/12345/my/schedules/upcoming.json")
      .with(query: window.merge(time_zone: "America/Los_Angeles"))
      .to_return(status: 200, body: body, headers: { "Content-Type" => "application/json" })
    account = stub_request(:get, "#{BASE_URL}/12345/reports/schedules/upcoming.json")
      .with(query: window.merge(time_zone: "Europe/Berlin"))
      .to_return(status: 200, body: body, headers: { "Content-Type" => "application/json" })

    @account.reports.get_my_upcoming_schedule(**window, time_zone: "America/Los_Angeles")
    @account.reports.upcoming(**window, time_zone: "Europe/Berlin")

    assert_requested my, times: 1
    assert_requested account, times: 1
  end

  def test_get_my_upcoming_schedule_requires_both_window_bounds
    assert_raises(ArgumentError) { @account.reports.get_my_upcoming_schedule(window_starts_on: "2026-06-01") }
    assert_raises(ArgumentError) { @account.reports.get_my_upcoming_schedule(window_ends_on: "2026-06-30") }
    assert_raises(ArgumentError) { @account.reports.get_my_upcoming_schedule }
  end

  # BC3 answers a malformed window with a bodiless 400.
  def test_get_my_upcoming_schedule_bad_window
    stub_request(:get, "#{BASE_URL}/12345/my/schedules/upcoming.json")
      .with(query: { window_starts_on: "nope", window_ends_on: "2026-06-30" })
      .to_return(status: 400, body: "")

    assert_raises(Basecamp::ValidationError) do
      @account.reports.get_my_upcoming_schedule(window_starts_on: "nope", window_ends_on: "2026-06-30")
    end
  end
end
