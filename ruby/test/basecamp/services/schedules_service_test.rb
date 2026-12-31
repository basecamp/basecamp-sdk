# frozen_string_literal: true

# Tests for the SchedulesService.
#
# Two layers here:
#
# * the generated, spec-conformant surface — get, list_entries, create_entry,
#   get_entry_occurrence, update_settings, and +replace_entry+, which writes
#   the whole writable state by sending an unset summary or description as ""
#   and an unset all_day as false;
# * the hand-written composites +update_entry+ (a GET, only to refuse a
#   recurring entry, then one PUT of the fields set) and +edit_entry+ (a GET,
#   then a PUT of the fields its block assigned),
#   prepended by the +on_load+ hook in basecamp.rb.
#
# Basecamp keeps every field a schedule entry update leaves out (bc3#15113),
# so these tests assert on captured bodies, key by key: what is absent
# matters as much as what is sent.
#
# Note: no trash_entry() — use recordings.trash() instead.

require "test_helper"

class SchedulesServiceTest < Minitest::Test
  include TestHelper

  ENTRY_PATH = "/12345/schedule_entries/789.json"
  ENTRY_URL = "#{BASE_URL}/12345/schedule_entries/789.json"

  # A recurring entry's GET, followed to one of its occurrences, reads that
  # occurrence; update_entry and edit_entry refuse it before any PUT.
  RECURRENCE = {
    "frequency" => "every_week", "days" => [ 5 ], "hour" => 6, "minute" => 0, "start_date" => "2026-06-05"
  }.freeze

  # The two people the canonical fixture carries as participants.
  PARTICIPANT_IDS = [ 1049715914, 1049715915 ].freeze

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def sample_schedule(id: 456)
    {
      "id" => id,
      "title" => "Schedule",
      "include_due_assignments" => true,
      "entries_count" => 5
    }
  end

  def sample_entry(id: nil, summary: nil)
    fixture = load_fixture("schedules/entry_get.json")
    fixture.merge "id" => id || fixture["id"], "summary" => summary || fixture["summary"]
  end

  # The canonical fixture with every writable field populated and distinct, so
  # "preserved", "cleared" and "echoed from the wrong key" are all
  # distinguishable in the PUT body.
  #
  # +url+ and +join_url+ carry deliberately different values: +url+ is the
  # entry's own Basecamp API URL (written by recordings/_recording, which
  # renders first) and +join_url+ is the join link. A composite that read +url+
  # would write the API URL into the join link, and only a fixture that
  # separates them can catch it.
  def full_entry(**overrides)
    load_fixture("schedules/entry_get.json").merge(
      "id" => 789,
      "summary" => "Team Meeting",
      "description" => "<div>Agenda in the doc.</div>",
      "starts_at" => "2026-06-05T06:00:00Z",
      "ends_at" => "2026-06-05T08:30:00Z",
      "all_day" => false,
      "url" => "https://3.basecampapi.com/12345/buckets/1/schedule_entries/789.json",
      "join_url" => "https://meet.example.com/team",
      "highlighted" => true
    ).merge(overrides)
  end

  # An all-day entry: the wire spells its bounds as bare dates, and its all_day
  # flag is the +true+ that a truthiness-based read would preserve by accident
  # and a defaulting one would destroy.
  def all_day_entry(**overrides)
    full_entry(
      "all_day" => true,
      "starts_at" => "2026-06-05",
      "ends_at" => "2026-06-05"
    ).merge(overrides)
  end

  # Captures every PUT body so a test can assert the exact request count and the
  # exact bytes, not just "a PUT happened".
  def capture_entry_put(response)
    captured = { bodies: [] }
    stub_request(:put, ENTRY_URL)
      .with { |req| captured[:bodies] << JSON.parse(req.body) }
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })
    captured
  end

  def stub_entry_get_and_put(entry: full_entry)
    stub_get(ENTRY_PATH, response_body: entry)
    capture_entry_put(entry)
  end

  # ---------------------------------------------------------------------
  # The generated surface.
  # ---------------------------------------------------------------------

  def test_get
    stub_get("/12345/schedules/456.json", response_body: sample_schedule)

    result = @account.schedules.get(schedule_id: 456)

    assert_equal 456, result["id"]
    assert_equal "Schedule", result["title"]
  end

  def test_list_entries
    entries = [ sample_entry, sample_entry(id: 790, summary: "Another Event") ]
    stub_get("/12345/schedules/456/entries.json", response_body: entries)

    result = @account.schedules.list_entries(schedule_id: 456).to_a

    assert_equal 2, result.length
    assert_equal "Project Kickoff Meeting", result[0]["summary"]
  end

  def test_get_entry
    stub_get("/12345/schedule_entries/789.json", response_body: sample_entry(id: 789))

    result = @account.schedules.get_entry(entry_id: 789)

    assert_equal 789, result["id"]
    assert_equal "Project Kickoff Meeting", result["summary"]
  end

  def test_create_entry
    new_entry = sample_entry(id: 999, summary: "New Event")
    stub_post("/12345/schedules/456/entries.json", response_body: new_entry)

    result = @account.schedules.create_entry(
      schedule_id: 456,
      summary: "New Event",
      starts_at: "2024-12-20T14:00:00Z",
      ends_at: "2024-12-20T15:00:00Z"
    )

    assert_equal 999, result["id"]
    assert_equal "New Event", result["summary"]
  end

  def test_create_entry_with_all_options
    new_entry = sample_entry(id: 1000, summary: "Full Event")
    stub_post("/12345/schedules/456/entries.json", response_body: new_entry)

    result = @account.schedules.create_entry(
      schedule_id: 456,
      summary: "Full Event",
      starts_at: "2024-12-25T00:00:00Z",
      ends_at: "2024-12-25T23:59:59Z",
      description: "<p>Holiday party!</p>",
      participant_ids: [ 1, 2, 3 ],
      all_day: true,
      notify: true
    )

    assert_equal "Full Event", result["summary"]
  end

  def test_create_entry_with_subscriptions
    new_entry = sample_entry(id: 1001, summary: "Quiet Event")
    stub_post("/12345/schedules/456/entries.json", response_body: new_entry)

    @account.schedules.create_entry(
      schedule_id: 456,
      summary: "Quiet Event",
      starts_at: "2024-12-20T14:00:00Z",
      ends_at: "2024-12-20T15:00:00Z",
      subscriptions: [ 111, 222 ]
    )

    assert_requested(:post, "#{BASE_URL}/12345/schedules/456/entries.json",
      body: hash_including("subscriptions" => [ 111, 222 ]))
  end

  def test_create_entry_with_recurrence
    recurrence = {
      "frequency" => "every_month", "days" => nil, "hour" => 15, "minute" => 0,
      "week_instance" => -1, "week_interval" => nil, "month_interval" => nil,
      "start_date" => "2026-01-27", "end_date" => "2026-12-31", "duration" => 3600
    }
    new_entry = sample_entry(id: 1002, summary: "Monthly review").merge("recurrence_schedule" => recurrence)
    stub_post("/12345/schedules/456/entries.json", response_body: new_entry)

    result = @account.schedules.create_entry(
      schedule_id: 456,
      summary: "Monthly review",
      starts_at: "2026-01-27T15:00:00Z",
      ends_at: "2026-01-27T16:00:00Z",
      recurrence_schedule: { frequency: "every_month", week_instance: -1 },
      recurs_until: "2026-12-31"
    )

    assert_requested(:post, "#{BASE_URL}/12345/schedules/456/entries.json",
      body: hash_including(
        "recurrence_schedule" => { "frequency" => "every_month", "week_instance" => -1 },
        "recurs_until" => "2026-12-31"
      ))
    assert_equal recurrence, result["recurrence_schedule"]
  end

  def test_create_entry_sends_time_zone_name
    stub_post("/12345/schedules/456/entries.json", response_body: sample_entry(id: 1003, summary: "Standup"))

    @account.schedules.create_entry(
      schedule_id: 456,
      summary: "Standup",
      starts_at: "2026-03-02T15:00:00Z",
      ends_at: "2026-03-02T15:15:00Z",
      recurrence_schedule: { frequency: "every_week" },
      time_zone_name: "America/Chicago"
    )

    assert_requested(:post, "#{BASE_URL}/12345/schedules/456/entries.json",
      body: hash_including("time_zone_name" => "America/Chicago"))
  end

  def test_get_entry_occurrence
    occurrence = sample_entry.merge("occurrence_date" => "2024-12-22")
    stub_get("/12345/schedule_entries/789/occurrences/2024-12-22.json", response_body: occurrence)

    result = @account.schedules.get_entry_occurrence(entry_id: 789, date: "2024-12-22")

    assert_equal "2024-12-22", result["occurrence_date"]
  end

  OCCURRENCE_URL = "#{BASE_URL}/12345/schedule_entries/789/occurrences/2024-12-22.json"

  def test_replace_entry_occurrence
    stub_request(:put, OCCURRENCE_URL)
      .to_return(status: 200, body: sample_entry.merge("id" => 790).to_json, headers: { "Content-Type" => "application/json" })

    result = @account.schedules.replace_entry_occurrence(
      entry_id: 789, date: "2024-12-22", starts_at: "2024-12-23T09:00:00Z", ends_at: "2024-12-23T10:00:00Z",
      apply_edits_to_future: true, recurrence_schedule: { "frequency" => "every_other_week" }
    )

    assert_equal 790, result["id"]
    assert_requested(:put, OCCURRENCE_URL, times: 1, body: {
      "starts_at" => "2024-12-23T09:00:00Z", "ends_at" => "2024-12-23T10:00:00Z",
      "apply_edits_to_future" => true, "recurrence_schedule" => { "frequency" => "every_other_week" }
    })
  end

  # A saved change has already split the series, so it is never sent again.
  def test_replace_entry_occurrence_is_sent_once
    stub_request(:put, OCCURRENCE_URL).to_return(status: 503)

    assert_raises(Basecamp::Error) do
      @account.schedules.replace_entry_occurrence(entry_id: 789, date: "2024-12-22", starts_at: "2024-12-23", ends_at: "2024-12-23")
    end

    assert_requested(:put, OCCURRENCE_URL, times: 1)
  end

  # The occurrence path ends in `{date}` (a string), not an `Id`-suffixed param.
  # resource_id must fall back to the entry id, never the date string.
  def test_get_entry_occurrence_operation_metadata
    events = []
    account = create_account_client(account_id: "12345", hooks: CapturingHooks.new(events))

    occurrence = sample_entry.merge("occurrence_date" => "2024-12-22")
    stub_get("/12345/schedule_entries/789/occurrences/2024-12-22.json", response_body: occurrence)

    account.schedules.get_entry_occurrence(entry_id: 789, date: "2024-12-22")

    event = events.find { |e| e[:event] == :on_operation_start }
    assert event, "Expected on_operation_start to fire"
    info = event[:info]
    assert_equal "schedules", info.service
    assert_equal "get_entry_occurrence", info.operation
    assert_equal 789, info.resource_id
  end

  def test_update_settings
    updated_schedule = sample_schedule.merge("include_due_assignments" => false)
    stub_put("/12345/schedules/456.json", response_body: updated_schedule)

    result = @account.schedules.update_settings(
      schedule_id: 456,
      include_due_assignments: false
    )

    assert_equal false, result["include_due_assignments"]
  end

  # ---------------------------------------------------------------------
  # replace_entry: writes the whole writable state. A clearable field the
  # caller leaves unset is sent cleared; participants, the join link and the
  # highlight stay off the wire when unset, so Basecamp keeps them.
  # ---------------------------------------------------------------------

  def test_replace_entry_sends_unset_fields_cleared_with_no_get
    captured = capture_entry_put(full_entry("summary" => "Updated Meeting"))

    result = @account.schedules.replace_entry(
      entry_id: 789,
      summary: "Updated Meeting",
      starts_at: "2026-06-05T06:00:00Z",
      ends_at: "2026-06-05T08:30:00Z"
    )

    assert_equal "Updated Meeting", result["summary"]
    # One request, no read-before-write.
    assert_requested :put, ENTRY_URL, times: 1
    assert_not_requested :get, ENTRY_URL
    assert_equal 1, captured[:bodies].length
    # The unset description and all-day flag go out cleared (explicitClears),
    # but replace_entry never invents a carve-out, so the server keeps the
    # participants, join link and highlight it holds.
    assert_equal({ "summary" => "Updated Meeting",
                   "starts_at" => "2026-06-05T06:00:00Z",
                   "ends_at" => "2026-06-05T08:30:00Z",
                   "description" => "",
                   "all_day" => false },
                 captured[:bodies].first)
  end

  def test_replace_entry_sends_explicitly_empty_carve_outs
    captured = capture_entry_put(full_entry)

    @account.schedules.replace_entry(
      entry_id: 789,
      summary: "Team Meeting",
      starts_at: "2026-06-05T06:00:00Z",
      ends_at: "2026-06-05T08:30:00Z",
      participant_ids: [],
      url: "",
      highlighted: false
    )

    body = captured[:bodies].first
    # compact_params strips only nil, so every stated empty survives: [] clears
    # the participants, "" clears the join link, false removes the highlight.
    assert_equal [], body["participant_ids"]
    assert_equal "", body["url"]
    assert_equal false, body["highlighted"]
  end

  def test_replace_entry_sends_an_unset_summary_as_empty
    captured = capture_entry_put(full_entry)

    @account.schedules.replace_entry(entry_id: 789, starts_at: "2026-06-05T06:00:00Z", ends_at: "2026-06-05T08:30:00Z")

    assert_equal({ "starts_at" => "2026-06-05T06:00:00Z", "ends_at" => "2026-06-05T08:30:00Z",
                   "summary" => "", "description" => "", "all_day" => false },
                 captured[:bodies].first)
  end

  def test_replace_entry_caller_set_values_win_over_the_fill
    raw = nil
    stub_request(:put, ENTRY_URL)
      .with { |req| raw = req.body }
      .to_return(status: 200, body: full_entry.to_json, headers: { "Content-Type" => "application/json" })

    @account.schedules.replace_entry(entry_id: 789, summary: "S", starts_at: "2026-06-05",
                                     ends_at: "2026-06-05", description: "<p>D</p>", all_day: true, notify: true)

    assert_equal({ "summary" => "S", "starts_at" => "2026-06-05", "ends_at" => "2026-06-05",
                   "description" => "<p>D</p>", "all_day" => true, "notify" => true },
                 JSON.parse(raw))
    %w[summary description all_day].each do |key|
      assert_equal 1, raw.scan("\"#{key}\":").length, "#{key} sent more than once"
    end
  end

  # ---------------------------------------------------------------------
  # update_entry / edit_entry
  # ---------------------------------------------------------------------

  # update_entry reads the entry first, only to refuse a recurring one (whose
  # PUT Basecamp redirects) or a read for another entry; the PUT carries only
  # what the caller set, never anything from the read.
  def test_update_entry_reads_then_puts_the_set_fields_alone
    captured = stub_entry_get_and_put

    result = @account.schedules.update_entry(entry_id: 789, summary: "Team Meeting & Kickoff")

    assert_equal 789, result["id"]
    assert_equal [ { "summary" => "Team Meeting & Kickoff" } ], captured[:bodies]
    assert_requested :get, ENTRY_URL, times: 1
  end

  def test_update_entry_read_revalidates_and_keeps_the_callers_other_headers
    captured = stub_entry_get_and_put
    options = Basecamp::RequestOptions.new(headers: { "Cache-Control" => "max-age=600", "X-App" => "yes" })

    @account.schedules.update_entry(entry_id: 789, summary: "fresh", request_options: options)

    assert_requested :get, ENTRY_URL, headers: { "Cache-Control" => "no-cache", "X-App" => "yes" }, times: 1
    assert_requested :put, ENTRY_URL, headers: { "Cache-Control" => "max-age=600", "X-App" => "yes" }, times: 1
    assert_equal [ { "summary" => "fresh" } ], captured[:bodies]
  end

  def test_update_entry_sends_explicit_empties_as_given
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, url: "", highlighted: false, participant_ids: [],
                                    description: "", all_day: false)

    assert_equal [ { "description" => "", "all_day" => false, "participant_ids" => [], "url" => "",
                     "highlighted" => false } ], captured[:bodies]
  end

  def test_update_entry_sends_notify_only_when_true
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, summary: "a", notify: true)
    @account.schedules.update_entry(entry_id: 789, summary: "b", notify: false)

    assert_equal [ { "summary" => "a", "notify" => true }, { "summary" => "b" } ], captured[:bodies]
  end

  def test_update_entry_with_nothing_set_sends_an_empty_body
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789)

    assert_equal [ {} ], captured[:bodies]
  end

  def test_update_entry_refuses_a_recurring_entry_before_any_put
    captured = stub_entry_get_and_put(entry: full_entry("recurrence_schedule" => RECURRENCE))

    error = assert_raises(Basecamp::UsageError) do
      @account.schedules.update_entry(entry_id: 789, summary: "never written")
    end

    assert_includes error.message, "recurs;"
    assert_includes error.hint, "get_entry_occurrence"
    assert_empty captured[:bodies]
  end

  def test_update_entry_refuses_a_read_for_another_entry
    captured = stub_entry_get_and_put(entry: full_entry("id" => 790))

    error = assert_raises(Basecamp::UsageError) do
      @account.schedules.update_entry(entry_id: 789, summary: "never written")
    end

    assert_includes error.hint, "replace_entry"
    assert_empty captured[:bodies]
  end

  # replace_entry makes no read, so a recurring entry's redirect reaches the
  # caller as an api error: the SDK follows no write's redirect.
  def test_replace_entry_of_a_recurring_entry_surfaces_the_redirect
    stub_request(:put, ENTRY_URL)
      .to_return(status: 302, headers: { "Location" => "#{BASE_URL}/12345/schedule_entries/789/occurrences/20260605.json" })

    error = assert_raises(Basecamp::ApiError) do
      @account.schedules.replace_entry(entry_id: 789, summary: "redirected", starts_at: "2026-06-05T06:00:00Z",
                                       ends_at: "2026-06-05T08:30:00Z")
    end

    assert_equal 302, error.http_status
    assert_requested :put, ENTRY_URL, times: 1
  end

  def test_update_entry_hooks_observe_get_entry_then_replace_entry
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    stub_entry_get_and_put

    account.schedules.update_entry(entry_id: 789, summary: "observed")

    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[schedules get_entry], %w[schedules replace_entry] ], \
                 starts.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  def test_edit_entry_seeds_every_field_and_sends_only_the_assigned
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      assert_equal "Team Meeting", entry.summary
      assert_equal "2026-06-05T06:00:00Z", entry.starts_at
      assert_equal "2026-06-05T08:30:00Z", entry.ends_at
      assert_equal "<div>Agenda in the doc.</div>", entry.description
      assert_equal false, entry.all_day
      assert_equal PARTICIPANT_IDS, entry.participant_ids
      # Seeded from join_url, never from the entry's own API url.
      assert_equal "https://meet.example.com/team", entry.url
      assert_equal true, entry.highlighted
      assert_nil entry.notify
      entry.description = ""
    end

    assert_equal [ { "description" => "" } ], captured[:bodies]
  end

  # An all-day entry's flag and bare-date bounds are never sent unless
  # assigned, so a summary edit can't turn it into a timed entry.
  def test_edit_entry_of_an_all_day_entry_leaves_its_flag_and_dates_off_the_wire
    captured = stub_entry_get_and_put(entry: all_day_entry)

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      assert_equal true, entry.all_day
      assert_equal "2026-06-05", entry.starts_at
      entry.summary = "Offsite"
    end

    assert_equal [ { "summary" => "Offsite" } ], captured[:bodies]
  end

  def test_edit_entry_sends_an_assignment_of_the_value_already_held
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      entry.url = entry.url
      entry.highlighted = entry.highlighted
      entry.all_day = entry.all_day
    end

    assert_equal [ { "all_day" => false, "url" => "https://meet.example.com/team", "highlighted" => true } ],
                 captured[:bodies]
  end

  def test_edit_entry_nil_assignment_travels_as_the_empty_value
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      entry.description = nil
      entry.url = nil
      entry.participant_ids = nil
    end

    assert_equal [ { "description" => "", "participant_ids" => [], "url" => "" } ], captured[:bodies]
  end

  %i[all_day highlighted].each do |field|
    define_method("test_edit_entry_refuses_a_nil_#{field}_without_put") do
      captured = stub_entry_get_and_put

      assert_raises(Basecamp::UsageError) do
        @account.schedules.edit_entry(entry_id: 789) { |entry| entry.public_send("#{field}=", nil) }
      end

      assert_empty captured[:bodies]
    end
  end

  def test_edit_entry_sends_notify_only_when_true
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) { |entry| entry.notify = false }
    @account.schedules.edit_entry(entry_id: 789) do |entry|
      entry.participant_ids = [ 7 ]
      entry.notify = true
    end

    assert_equal [ { "participant_ids" => [ 7 ], "notify" => true } ], captured[:bodies]
  end

  def test_edit_entry_that_assigns_nothing_sends_no_put_and_returns_the_read
    captured = stub_entry_get_and_put

    result = @account.schedules.edit_entry(entry_id: 789) { |entry| entry.summary }

    assert_equal "Team Meeting", result["summary"]
    assert_empty captured[:bodies]
  end

  # The reference reads a string person id through its decoder; the seed does
  # the same, through Ids.person_from_wire, and a sentinel reads as person 0.
  def test_edit_entry_reads_string_and_sentinel_participant_ids_as_the_reference_does
    entry = full_entry(
      "participants" => [
        { "id" => "1049715914", "name" => "Victor Cooper" },
        { "id" => "basecamp", "name" => "Basecamp" }
      ]
    )
    captured = stub_entry_get_and_put(entry: entry)

    @account.schedules.edit_entry(entry_id: 789) do |fields|
      assert_equal [ 1049715914, 0 ], fields.participant_ids
      fields.participant_ids = fields.participant_ids
    end

    assert_equal [ { "participant_ids" => [ 1049715914, 0 ] } ], captured[:bodies]
  end

  def test_edit_entry_block_error_aborts_without_put
    captured = stub_entry_get_and_put

    assert_raises(RuntimeError) do
      @account.schedules.edit_entry(entry_id: 789) do |entry|
        entry.summary = "never sent"
        raise "boom"
      end
    end

    assert_empty captured[:bodies]
  end

  def test_edit_entry_requires_a_block
    assert_raises(ArgumentError) { @account.schedules.edit_entry(entry_id: 789) }
  end

  def test_edit_entry_refuses_a_recurring_entry_before_the_block_runs
    captured = stub_entry_get_and_put(entry: full_entry("recurrence_schedule" => RECURRENCE))
    ran = false

    error = assert_raises(Basecamp::UsageError) do
      @account.schedules.edit_entry(entry_id: 789) { |_entry| ran = true }
    end

    assert_includes error.hint, "get_entry_occurrence"
    assert_not ran, "the block ran on an occurrence's read"
    assert_empty captured[:bodies]
  end

  def test_edit_entry_refuses_a_read_for_another_entry
    captured = stub_entry_get_and_put(entry: full_entry("id" => 790))
    ran = false

    assert_raises(Basecamp::UsageError) do
      @account.schedules.edit_entry(entry_id: 789) { |_entry| ran = true }
    end

    assert_not ran
    assert_empty captured[:bodies]
  end

  def test_edit_entry_refuses_a_read_that_is_not_an_object
    stub_get(ENTRY_PATH, response_body: [])
    captured = capture_entry_put(full_entry)

    assert_raises(Basecamp::ApiError) do
      @account.schedules.edit_entry(entry_id: 789) { |entry| entry.summary = "never sent" }
    end

    assert_empty captured[:bodies]
  end

  [ true, false ].each do |notify|
    define_method("test_edit_entry_assigning_only_notify_#{notify}_sends_no_put") do
      captured = stub_entry_get_and_put

      entry = @account.schedules.edit_entry(entry_id: 789) { |fields| fields.notify = notify }

      assert_equal "Team Meeting", entry["summary"]
      assert_empty captured[:bodies]
    end
  end

  def test_edit_entry_sends_fields_changed_in_place
    captured = stub_entry_get_and_put
    seeded = nil

    @account.schedules.edit_entry(entry_id: 789) do |e|
      seeded = e.participant_ids.dup
      e.participant_ids << 5
    end

    assert_equal [ { "participant_ids" => seeded + [ 5 ] } ], captured[:bodies]
  end

  def test_edit_entry_hooks_observe_get_entry_then_replace_entry
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    stub_entry_get_and_put

    account.schedules.edit_entry(entry_id: 789) { |entry| entry.summary = "observed" }

    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[schedules get_entry], %w[schedules replace_entry] ], \
                 starts.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  private

  # Captures the OperationInfo passed to on_operation_start so tests can assert
  # the metadata emitted by the real generated service call.
  class CapturingHooks
    include Basecamp::Hooks

    def initialize(events)
      @events = events
    end

    def on_operation_start(info)
      @events << { event: :on_operation_start, info: info }
    end
  end

  class TrackingHooks
    include Basecamp::Hooks

    def initialize(events)
      @events = events
    end

    def on_operation_start(info)
      @events << { event: :on_operation_start, info: info }
    end

    def on_operation_end(info, result)
      @events << { event: :on_operation_end, info: info, result: result }
    end
  end
end
