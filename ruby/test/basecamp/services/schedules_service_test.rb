# frozen_string_literal: true

# Tests for the SchedulesService.
#
# Two layers here:
#
# * the generated, spec-conformant surface — get, list_entries, create_entry,
#   get_entry_occurrence, update_settings, and the raw full-replace
#   +replace_entry+;
# * the hand-written merge-safe composites +update_entry+ and +edit_entry+,
#   prepended by the +on_load+ hook in basecamp.rb.
#
# BC3's Schedules::EntriesController#update rebuilds the recordable from the
# submitted params, so PUT /schedule_entries/{id} is a FULL REPLACE: a body that
# omits +description+ erases it, and one that omits +summary+ erases that too
# (the entry then reads back as "Untitled"). Three writable members are the
# exception — +participant_ids+, +url+ and +highlighted+ are seeded from the
# existing recordable when the request does not address them — which is why the
# composites split the writable set in two and why these tests assert on
# captured bodies, key by key, rather than on the response.
#
# Note: no trash_entry() — use recordings.trash() instead.

require "test_helper"

class SchedulesServiceTest < Minitest::Test
  include TestHelper

  ENTRY_PATH = "/12345/schedule_entries/789.json"
  ENTRY_URL = "#{BASE_URL}/12345/schedule_entries/789.json"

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

  # The five full-state members as the composite resends them off an untouched
  # read of +full_entry+.
  def preserved_full_state
    {
      "summary" => "Team Meeting",
      "starts_at" => "2026-06-05T06:00:00Z",
      "ends_at" => "2026-06-05T08:30:00Z",
      "description" => "<div>Agenda in the doc.</div>",
      "all_day" => false
    }
  end

  def assert_no_carve_outs(body)
    assert_not_includes body.keys, "participant_ids", "an unaddressed participant list must stay off the wire"
    assert_not_includes body.keys, "url", "an unaddressed join link must stay off the wire"
    assert_not_includes body.keys, "highlighted", "an unaddressed highlight must stay off the wire"
    assert_not_includes body.keys, "notify", "notify is a directive; it is never resent"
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
  # replace_entry: the full-replacement PUT.
  #
  # Sharp by construction — every replaced field the caller leaves unset is
  # sent cleared; the three carve-outs the server preserves stay off the wire. +replace_entry+ keeps that raw
  # operation reachable; the composites below blunt it.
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
  # update_entry / edit_entry: the merge-safe composites (GET then PUT).
  # ---------------------------------------------------------------------

  def test_update_entry_merges_unset_full_state_fields
    captured = stub_entry_get_and_put

    result = @account.schedules.update_entry(entry_id: 789, summary: "Team Meeting & Kickoff")

    assert_equal 789, result["id"]
    assert_requested :get, ENTRY_URL, times: 1
    assert_equal 1, captured[:bodies].length
    # The four unmentioned full-state fields are carried out of the GET, and
    # nothing else rides along.
    assert_equal preserved_full_state.merge("summary" => "Team Meeting & Kickoff"),
                 captured[:bodies].first
  end

  # The carve-outs are the whole point: a populated read-back carries a join
  # link, a highlight and two participants, and NONE of them may be seeded onto
  # the wire. Resending them is redundant (BC3 preserves them) and echoing the
  # response's own +url+ would store the entry's API URL as the join link.
  def test_update_entry_never_echoes_the_read_back_carve_outs
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, summary: "Team Meeting & Kickoff")

    body = captured[:bodies].first
    assert_no_carve_outs body
    assert_not_equal "https://3.basecampapi.com/12345/buckets/1/schedule_entries/789.json", body["url"]
    assert_not_equal "https://meet.example.com/team", body["url"]
  end

  def test_update_entry_addresses_carve_outs
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(
      entry_id: 789, url: "https://meet.example.com/new-room", highlighted: true
    )

    body = captured[:bodies].first
    assert_equal "https://meet.example.com/new-room", body["url"]
    assert_equal true, body["highlighted"]
    # The full state still rides along untouched...
    assert_equal "Team Meeting", body["summary"]
    assert_equal "2026-06-05T06:00:00Z", body["starts_at"]
    # ...and the carve-out the caller did NOT name stays off the wire.
    assert_not_includes body.keys, "participant_ids"
  end

  # An explicitly empty carve-out is an ADDRESS, not an absence. All three have
  # a falsy-in-other-languages spelling, and all three must survive.
  def test_update_entry_clears_carve_outs_with_explicit_empties
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, url: "", highlighted: false, participant_ids: [])

    body = captured[:bodies].first
    assert_includes body.keys, "url"
    assert_equal "", body["url"]
    assert_includes body.keys, "highlighted"
    assert_equal false, body["highlighted"]
    assert_includes body.keys, "participant_ids"
    assert_equal [], body["participant_ids"]
  end

  def test_update_entry_addresses_participant_ids
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, participant_ids: [ 1049715914 ])

    assert_equal [ 1049715914 ], captured[:bodies].first["participant_ids"]
  end

  # The read-back BC3 serves for an embedded person on some payloads: a STRING
  # id and no "personable_type" key. The reference reads these through its
  # decoder -- generated ScheduleEntry.Participants is []Person, and
  # Person.Id is types.FlexibleInt64 -- so its merge-safe read sees the number
  # and completes the update.
  #
  # Ruby has no decoder on the generated path, and the positional normalizer does
  # not reach schedules: covering it by running on every response over-reached,
  # because the same "creator" / "participants" keys hold plain-int64 people on
  # UpcomingScheduleEntry, which the reference refuses. So the string arrives at
  # MergeSafe untouched, and MergeSafe reads it through Ids.person_from_wire --
  # decoder coverage at exactly this field, not normalizer reach at every field
  # so named. These tests pinned the refusal while that was a known divergence;
  # they are flipped to what the reference does.
  def entry_with_untagged_string_participants
    full_entry(
      "participants" => [
        { "id" => "1049715914", "name" => "Victor Cooper" },
        { "id" => "1049715915", "name" => "Ann Wells" }
      ]
    )
  end

  def test_update_entry_completes_with_string_participant_ids_as_the_reference_does
    captured = stub_entry_get_and_put(entry: entry_with_untagged_string_participants)

    @account.schedules.update_entry(entry_id: 789, summary: "Team Meeting & Kickoff")

    assert_equal "Team Meeting & Kickoff", captured[:bodies].first["summary"]
    # Read, not written: participant_ids is a carve-out that reaches the wire
    # only when addressed, as it does in the reference.
    assert_not captured[:bodies].first.key?("participant_ids")
  end

  def test_edit_entry_reads_string_participant_ids_as_the_reference_does
    captured = stub_entry_get_and_put(entry: entry_with_untagged_string_participants)

    @account.schedules.edit_entry(entry_id: 789) do |fields|
      read_back = fields.participant_ids
      assert_equal [ 1049715914, 1049715915 ], read_back
      fields.participant_ids = read_back
    end

    assert_equal [ 1049715914, 1049715915 ], captured[:bodies].first["participant_ids"]
  end

  def test_edit_entry_reads_a_sentinel_participant_as_the_system_actor_the_reference_names
    # The reference reads "basecamp" here as person 0, through FlexibleInt64, and
    # appends it. That is its DECODER's rule at this field, which is the route
    # MergeSafe takes now -- not the normalizer's, whose over-reach was minting 0
    # on UpcomingScheduleEntry, a plain-int64 person the reference refuses.
    # MergeSafe never reads that schema. Confirmed with the operator on card 42:
    # follow the reference.
    entry = full_entry("participants" => [ { "id" => "basecamp", "name" => "Basecamp" } ])
    captured = stub_entry_get_and_put(entry: entry)

    @account.schedules.edit_entry(entry_id: 789) do |fields|
      fields.participant_ids = fields.participant_ids
    end

    assert_equal [ 0 ], captured[:bodies].first["participant_ids"]
  end

  # notify is a directive, not state: it has nothing in the read-back to seed
  # it from, so it reaches the wire only when the caller says so.
  def test_update_entry_sends_notify_only_when_addressed
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, summary: "Quiet change")
    @account.schedules.update_entry(entry_id: 789, summary: "Loud change", notify: true)

    assert_not_includes captured[:bodies].first.keys, "notify"
    assert_equal true, captured[:bodies].last["notify"]
  end

  # all_day is the field a truthiness-based read destroys: false is the value it
  # most needs to admit, and defaulting a missing one to false would turn an
  # all-day event into a midnight-to-midnight timed one.
  def test_update_entry_preserves_a_false_all_day
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, summary: "Still timed")

    assert_includes captured[:bodies].first.keys, "all_day"
    assert_equal false, captured[:bodies].first["all_day"]
  end

  # The mirror: an all-day entry keeps its flag AND its bare-date bounds. The
  # wire spells an all-day entry's bounds as dates, so the composite must
  # round-trip the string verbatim rather than parse and reformat it.
  def test_update_entry_round_trips_an_all_day_entry_verbatim
    captured = stub_entry_get_and_put(entry: all_day_entry)

    @account.schedules.update_entry(entry_id: 789, summary: "Offsite")

    body = captured[:bodies].first
    assert_equal true, body["all_day"]
    assert_equal "2026-06-05", body["starts_at"]
    assert_equal "2026-06-05", body["ends_at"]
  end

  def test_update_entry_clears_description_with_explicit_empty_string
    captured = stub_entry_get_and_put

    @account.schedules.update_entry(entry_id: 789, description: "")

    body = captured[:bodies].first
    assert_includes body.keys, "description"
    assert_equal "", body["description"]
    assert_not_nil body["description"], "a clear must travel as \"\", never as JSON null"
    assert_equal "Team Meeting", body["summary"]
  end

  def test_update_entry_hooks_observe_get_entry_then_replace_entry
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    stub_entry_get_and_put

    account.schedules.update_entry(entry_id: 789, summary: "observed")

    # The composite composes the public get_entry and replace_entry, so hooks
    # see the two wire operations rather than one synthetic composite.
    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[schedules get_entry], %w[schedules replace_entry] ], \
                 starts.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  def test_edit_entry_puts_full_state_back
    captured = stub_entry_get_and_put

    result = @account.schedules.edit_entry(entry_id: 789) do |entry|
      assert_equal "Team Meeting", entry.summary
      assert_equal "<div>Agenda in the doc.</div>", entry.description
      assert_equal false, entry.all_day
      entry.summary = "🚨 #{entry.summary}"
    end

    assert_equal 789, result["id"]
    assert_equal preserved_full_state.merge("summary" => "🚨 Team Meeting"), captured[:bodies].first
  end

  # The carve-out getters are seeded FOR READING, so a block can inspect the
  # current values before deciding. Reading alone must not put them on the wire.
  def test_edit_entry_exposes_the_read_back_carve_outs_without_sending_them
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      # join_url, not url: the response's url is the entry's own API URL.
      assert_equal "https://meet.example.com/team", entry.url
      assert_equal true, entry.highlighted
      assert_equal PARTICIPANT_IDS, entry.participant_ids
      assert_nil entry.notify, "nothing in the response seeds a directive"
      entry.summary = "Team Sync"
    end

    body = captured[:bodies].first
    assert_equal "Team Sync", body["summary"]
    assert_no_carve_outs body
  end

  # Dirty tracking is by SETTER INVOCATION, not by diffing against the
  # read-back. Assigning a carve-out the value the GET just returned is an
  # address like any other: a diff would drop it, and the server would then hold
  # whatever a concurrent writer left there instead of the value the caller
  # stated.
  def test_edit_entry_sends_a_carve_out_assigned_its_own_read_back_value
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      read_back_url = entry.url
      read_back_highlight = entry.highlighted
      entry.url = read_back_url
      entry.highlighted = read_back_highlight
    end

    body = captured[:bodies].first
    assert_equal "https://meet.example.com/team", body["url"]
    assert_equal true, body["highlighted"]
    assert_not_includes body.keys, "participant_ids"
  end

  def test_edit_entry_clears_a_carve_out
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      entry.url = ""
      entry.highlighted = false
      entry.participant_ids = []
    end

    body = captured[:bodies].first
    assert_equal "", body["url"]
    assert_equal false, body["highlighted"]
    assert_equal [], body["participant_ids"]
  end

  def test_edit_entry_clears_description_present_and_empty
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) { |entry| entry.description = "" }

    body = captured[:bodies].first
    assert_includes body.keys, "description"
    assert_equal "", body["description"]
    assert_not_nil body["description"], "a clear must travel as \"\", never as JSON null"
    assert_equal "Team Meeting", body["summary"]
    assert_no_carve_outs body
  end

  # nil is the empty spelling for a String or Array member: compact_params would
  # drop it, turning a stated clear back into an omission, so put_entry_fields
  # normalises it.
  def test_edit_entry_nil_assignment_travels_as_the_empty_value
    captured = stub_entry_get_and_put

    @account.schedules.edit_entry(entry_id: 789) do |entry|
      entry.description = nil
      entry.url = nil
      entry.participant_ids = nil
    end

    body = captured[:bodies].first
    assert_equal "", body["description"]
    assert_equal "", body["url"]
    assert_equal [], body["participant_ids"]
  end

  # A boolean has no empty value, so nil there is caller error, not a clear.
  # Dropping it silently would hand the decision back to the server's rebuild.
  %i[all_day highlighted notify].each do |field|
    define_method("test_edit_entry_refuses_a_nil_#{field}") do
      captured = stub_entry_get_and_put

      error = assert_raises(Basecamp::UsageError) do
        @account.schedules.edit_entry(entry_id: 789) { |entry| entry.public_send("#{field}=", nil) }
      end

      assert_includes error.message, "schedule entry #{field} must be true or false, not nil"
      assert_equal Basecamp::ErrorCode::USAGE, error.code
      assert_not_requested :put, ENTRY_URL
      assert_empty captured[:bodies]
    end
  end

  def test_edit_entry_block_error_aborts_without_put
    captured = stub_entry_get_and_put

    assert_raises(RuntimeError) do
      @account.schedules.edit_entry(entry_id: 789) do |entry|
        entry.summary = "never written"
        raise "abort"
      end
    end

    assert_empty captured[:bodies]
    assert_not_requested :put, ENTRY_URL
  end

  def test_edit_entry_requires_a_block
    assert_raises(ArgumentError) { @account.schedules.edit_entry(entry_id: 789) }
  end

  # A recurring entry's GET, followed to one of its occurrences, reads that
  # occurrence: writing it back would replace the entry with one occurrence's
  # fields. Both composites stop before the block runs or a PUT is sent.
  RECURRENCE = {
    "frequency" => "every_week", "days" => [ 5 ], "hour" => 6, "minute" => 0, "start_date" => "2026-06-05"
  }.freeze

  def test_update_entry_refuses_a_recurring_entry_before_any_put
    captured = stub_entry_get_and_put(entry: full_entry("recurrence_schedule" => RECURRENCE))

    error = assert_raises(Basecamp::UsageError) do
      @account.schedules.update_entry(entry_id: 789, summary: "never written")
    end

    assert_equal "usage", error.code
    assert_includes error.hint, "get_entry_occurrence"
    assert_empty captured[:bodies]
    assert_not_requested :put, ENTRY_URL
  end

  def test_edit_entry_refuses_a_recurring_entry_before_the_block_runs
    captured = stub_entry_get_and_put(entry: full_entry("recurrence_schedule" => RECURRENCE))
    ran = false

    assert_raises(Basecamp::UsageError) do
      @account.schedules.edit_entry(entry_id: 789) { |_entry| ran = true }
    end

    assert_not ran, "the block ran on an occurrence's read"
    assert_empty captured[:bodies]
  end

  def test_update_and_edit_entry_refuse_a_read_for_another_entry
    captured = stub_entry_get_and_put(entry: full_entry("id" => 790))

    update_error = assert_raises(Basecamp::UsageError) do
      @account.schedules.update_entry(entry_id: 789, summary: "never written")
    end
    assert_raises(Basecamp::UsageError) do
      @account.schedules.edit_entry(entry_id: 789) { |entry| entry.summary = "never written" }
    end

    assert_includes update_error.hint, "replace_entry"
    assert_empty captured[:bodies]
    assert_not_requested :put, ENTRY_URL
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

  # ---------------------------------------------------------------------
  # A malformed GET field must never reach the full-replace PUT (#576).
  #
  # update_entry/edit_entry GET the entry, read each writable field, and PUT the
  # full representation back, so every value read is written — including one the
  # caller never mentioned. Ruby's +||+ treats only nil and false as falsy, so a
  # plain <tt>body["description"] || ""</tt> ERASES the field on +false+ and
  # passes arrays, hashes, numbers and +true+ straight through to be written
  # verbatim. There is no typed decoder between the GET and the read: the
  # generated +get_entry+ returns a raw Hash.
  #
  # The assertion that matters is the ORDERING — assert_not_requested :put. A
  # guard that fires after the PUT has already lost the field.
  # ---------------------------------------------------------------------

  MALFORMED_VALUES = [ false, 0, [], {}, 42, true, [ "x" ], { "a" => 1 } ].freeze
  WRITABLE_STRINGS = %w[summary starts_at ends_at description].freeze

  WRITABLE_STRINGS.each do |field|
    MALFORMED_VALUES.each do |malformed|
      define_method("test_update_entry_refuses_a_malformed_#{field}_#{malformed.inspect}") do
        captured = stub_entry_get_and_put(entry: full_entry(field => malformed))

        # Addresses a carve-out only, so nothing the caller passed masks the
        # malformed full-state field.
        error = assert_raises(Basecamp::ApiError) do
          @account.schedules.update_entry(entry_id: 789, highlighted: true)
        end

        assert_includes error.message, "Schedule entry field #{field.inspect} is not a string"
        # api_error, not usage: the value arrived in a successful API response.
        assert_equal Basecamp::ErrorCode::API, error.code
        assert_requested :get, ENTRY_URL, times: 1
        assert_not_requested :put, ENTRY_URL
        assert_empty captured[:bodies]
      end
    end

    define_method("test_edit_entry_refuses_a_malformed_#{field}_before_writing") do
      captured = stub_entry_get_and_put(entry: full_entry(field => 42))

      error = assert_raises(Basecamp::ApiError) do
        @account.schedules.edit_entry(entry_id: 789) { |entry| entry.summary = "New summary" }
      end

      assert_includes error.message, "Schedule entry field #{field.inspect} is not a string"
      assert_not_requested :put, ENTRY_URL
      assert_empty captured[:bodies]
    end
  end

  # summary, starts_at and ends_at are @required on the response and BC3 can
  # never render them absent, null or blank: Schedule::Entry#summary is
  # <tt>super.presence || "Untitled"</tt>, and starts_at/ends_at are NOT NULL
  # columns every partial emits. Coalescing any of them to "" would blank a real
  # value on a call that never mentioned the field.
  REQUIRED_STRINGS = %w[summary starts_at ends_at].freeze
  MANGLERS = {
    "missing" => ->(entry, field) { entry.except(field) },
    "nil" => ->(entry, field) { entry.merge(field => nil) },
    "blank" => ->(entry, field) { entry.merge(field => "   ") }
  }.freeze

  REQUIRED_STRINGS.each do |field|
    MANGLERS.each do |label, mangle|
      define_method("test_update_entry_refuses_a_#{label}_#{field}_before_writing") do
        captured = stub_entry_get_and_put(entry: mangle.call(full_entry, field))

        error = assert_raises(Basecamp::ApiError) do
          @account.schedules.update_entry(entry_id: 789, highlighted: true)
        end

        assert_includes error.message, %(Schedule entry field "#{field}" is required)
        assert_equal Basecamp::ErrorCode::API, error.code
        assert_not_requested :put, ENTRY_URL
        assert_empty captured[:bodies]
      end

      define_method("test_edit_entry_refuses_a_#{label}_#{field}_before_writing") do
        captured = stub_entry_get_and_put(entry: mangle.call(full_entry, field))

        assert_raises(Basecamp::ApiError) do
          @account.schedules.edit_entry(entry_id: 789) { |entry| entry.summary = "New summary" }
        end

        assert_not_requested :put, ENTRY_URL
        assert_empty captured[:bodies]
      end
    end
  end

  # all_day is @required and NOT NULL DEFAULT false. Absent or null is a
  # malformed response, and the guard cannot be a truthiness test — false is the
  # value it most needs to admit.
  [ "missing", "nil" ].each do |label|
    define_method("test_update_entry_refuses_a_#{label}_all_day_before_writing") do
      entry = label == "missing" ? full_entry.except("all_day") : full_entry("all_day" => nil)
      captured = stub_entry_get_and_put(entry: entry)

      error = assert_raises(Basecamp::ApiError) do
        @account.schedules.update_entry(entry_id: 789, summary: "New summary")
      end

      assert_includes error.message, %(Schedule entry field "all_day" is required)
      assert_equal Basecamp::ErrorCode::API, error.code
      assert_not_requested :put, ENTRY_URL
      assert_empty captured[:bodies]
    end
  end

  # 0/1 and "true" are refused rather than coerced, for the same reason a
  # non-string field is: JSON has a boolean type and the server uses it.
  [ 0, 1, "true", "false", [], {} ].each do |malformed|
    define_method("test_update_entry_refuses_a_non_boolean_all_day_#{malformed.inspect}") do
      captured = stub_entry_get_and_put(entry: full_entry("all_day" => malformed))

      error = assert_raises(Basecamp::ApiError) do
        @account.schedules.update_entry(entry_id: 789, summary: "New summary")
      end

      assert_includes error.message, %(Schedule entry field "all_day" is not a boolean)
      assert_not_requested :put, ENTRY_URL
      assert_empty captured[:bodies]
    end
  end

  # The other half of the rule, for an OPTIONAL field: missing and nil are not
  # malformed, they are empty. "" is what the server already holds.
  { "missing" => ->(entry) { entry.except("description") },
    "nil" => ->(entry) { entry.merge("description" => nil) } }.each do |label, mangle|
    define_method("test_a_#{label}_description_stays_genuinely_empty") do
      captured = stub_entry_get_and_put(entry: mangle.call(full_entry))

      @account.schedules.update_entry(entry_id: 789, summary: "New summary")

      assert_equal "", captured[:bodies].first["description"]
      assert_equal "New summary", captured[:bodies].first["summary"]
    end
  end

  # The carve-out seeds are read through the same guards even though they only
  # ever reach the wire on an explicit address: a block inspecting a corrupt
  # value would decide on garbage.
  def test_update_entry_refuses_a_malformed_join_url
    captured = stub_entry_get_and_put(entry: full_entry("join_url" => 42))

    error = assert_raises(Basecamp::ApiError) do
      @account.schedules.update_entry(entry_id: 789, summary: "New summary")
    end

    assert_includes error.message, %(Schedule entry field "join_url" is not a string)
    assert_not_requested :put, ENTRY_URL
    assert_empty captured[:bodies]
  end

  # A plain digit string was a row here — <tt>{ "id" => "1049715914" }</tt>,
  # refused as "not an integer" — and it is not malformed at all: it is how BC3
  # spells an embedded person's id, and the reference normalizes it to the
  # number before its own merge-safe read ever sees it
  # (normalizeEmbeddedPersonIds, go/pkg/basecamp/normalize.go:83). The row
  # pinned this SDK refusing a body the reference updates. What remains below is
  # what stays malformed after normalization: an id out of int64 range, which
  # the reference also leaves a string, and ids of a type no normalization
  # touches. The reference's decoder fails the READ on every id row, and so does
  # this SDK now: GetScheduleEntry decodes participants[].id as FlexibleInt64
  # (Basecamp::PersonIdSites), so the refusal names the read, not the field.
  [
    [ "a non-array", "nope", %(Schedule entry field "participants" is not an array) ],
    [ "a non-object element", [ 42 ], %(Schedule entry field "participants"[0] is not an object) ],
    [ "a boolean id", [ { "id" => true } ], %(GetScheduleEntry returned a person id at participants) ],
    [ "a null id", [ { "id" => nil } ], %(GetScheduleEntry returned a person id at participants) ],
    [ "a float id", [ { "id" => 12.5 } ], %(GetScheduleEntry returned a person id at participants) ],
    [ "an id beyond int64", [ { "id" => 2**63 } ], %(GetScheduleEntry returned a person id at participants) ],
    [ "an out of range string id", [ { "id" => "18446744073709551616" } ],
      %(GetScheduleEntry returned a person id at participants) ]
  ].each do |label, participants, message|
    define_method("test_update_entry_refuses_#{label.tr(" ", "_")}_in_participants") do
      captured = stub_entry_get_and_put(entry: full_entry("participants" => participants))

      error = assert_raises(Basecamp::ApiError) do
        @account.schedules.update_entry(entry_id: 789, summary: "New summary")
      end

      assert_includes error.message, message
      assert_not_requested :put, ENTRY_URL
      assert_empty captured[:bodies]
    end
  end

  # The other half of the same guard: a participant id the reference ACCEPTS
  # must not be refused here. A person's id is the one field the generated model
  # decodes flexibly, so a bare string id is the number it spells, a non-numeric
  # sentinel is the system actor 0, an absent id is the zero value and a null
  # ELEMENT is the zero Person. Measured through the reference's own EditEntry
  # composite; an explicit <tt>"id" => nil</tt> is NOT absent and still fails the
  # read, which is the row above.
  [ [ "a bare string id", [ { "id" => "1049715914" } ], [ 1049715914 ] ],
    [ "a plus-signed string id", [ { "id" => "+5" } ], [ 5 ] ],
    [ "a sentinel id", [ { "id" => "basecamp" } ], [ 0 ] ],
    [ "an element with no id", [ { "name" => "Victor" } ], [ 0 ] ],
    [ "a null element", [ nil ], [ 0 ] ],
    [ "one person and one system actor", [ { "id" => 7 }, { "id" => "basecamp" } ], [ 7, 0 ] ]
  ].each do |label, participants, expected|
    # The seed only reaches the wire on an explicit address, so the block
    # re-addresses it with exactly what the guard read — the reference's
    # `f.SetParticipantIDs(f.ParticipantIDs())`, which is how the oracle
    # measured the projection at this site.
    define_method("test_edit_entry_reads_#{label.tr(" ", "_")}_the_way_the_reference_does") do
      captured = stub_entry_get_and_put(entry: full_entry("participants" => participants))

      @account.schedules.edit_entry(entry_id: 789) do |e|
        read_back = e.participant_ids
        assert_equal expected, read_back
        e.participant_ids = read_back
      end

      assert_equal expected, captured[:bodies].first["participant_ids"]
    end
  end

  # One level up from the field guards: a successful GET can return a scalar, an
  # Array or nil, and <tt>body["summary"]</tt> would raise a raw TypeError on an
  # Integer or Array — or return a silent nil substring match on a String —
  # instead of the documented statusless api_error. It is also the shape a
  # recurring entry's 302 lands on, since the SDK reads a redirect target it did
  # not ask for rather than following it into an entry partial.
  [ 42, "nope", nil, [ "a" ], true ].each do |body|
    define_method("test_update_entry_refuses_a_non_object_response_body_#{body.inspect}") do
      # stub_get passes Strings through verbatim, so encode first: a bare `nope`
      # is not JSON and would fail transport decode before the guard.
      stub_get(ENTRY_PATH, response_body: body.to_json)
      captured = capture_entry_put(full_entry)

      error = assert_raises(Basecamp::ApiError) do
        @account.schedules.update_entry(entry_id: 789, summary: "New summary")
      end

      assert_includes error.message, "GetScheduleEntry returned"
      assert_includes error.message, "where a schedule entry object was expected"
      assert_equal Basecamp::ErrorCode::API, error.code
      assert_not_requested :put, ENTRY_URL
      assert_empty captured[:bodies]
    end

    define_method("test_edit_entry_refuses_a_non_object_response_body_#{body.inspect}") do
      stub_get(ENTRY_PATH, response_body: body.to_json)
      captured = capture_entry_put(full_entry)

      assert_raises(Basecamp::ApiError) do
        @account.schedules.edit_entry(entry_id: 789) { |entry| entry.summary = "New summary" }
      end

      assert_not_requested :put, ENTRY_URL
      assert_empty captured[:bodies]
    end
  end

  # The malformed value is interpolated into the message, so SPEC section 9's
  # 500-byte cap has to survive a huge body.
  def test_malformed_message_is_capped
    stub_entry_get_and_put(entry: full_entry("description" => [ "x" ] * 50_000))

    error = assert_raises(Basecamp::ApiError) do
      @account.schedules.update_entry(entry_id: 789, summary: "New summary")
    end

    assert_operator error.message.bytesize, :<=, 500
  end

  # The malformed-response errors point at the deliberate-overwrite escape
  # hatch, and it has to name a method that actually exists on the service.
  def test_malformed_error_names_the_escape_hatch
    stub_entry_get_and_put(entry: full_entry("description" => 42))

    error = assert_raises(Basecamp::ApiError) do
      @account.schedules.update_entry(entry_id: 789, summary: "New summary")
    end

    assert_includes error.hint, Basecamp::Services::SchedulesExtensions::ESCAPE_HATCH
    assert_respond_to @account.schedules, :replace_entry
    assert_not error.retryable, "re-requesting cannot repair a malformed body"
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
