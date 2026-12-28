# frozen_string_literal: true

# Tests for the RecordingsService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - list_events() moved to EventsService
# - subscribe/unsubscribe/get_subscription() moved to SubscriptionsService
# - set_client_visibility() moved to ClientVisibilityService
# - No client-side validation (API validates)
# - bucket param is string, not array
# - Single-resource paths carry .json (get)

require "test_helper"

class RecordingsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  # Sourced from the shared recordings/get.json fixture (the validated source of
  # truth). It is a Message recording, so the rich-text companion array it
  # carries is content_attachments (one inline file); description_attachments is
  # absent for this type.
  def sample_recording(id: nil, title: nil)
    fixture = load_fixture("recordings/get.json")
    fixture.merge "id" => id || fixture["id"], "title" => title || fixture["title"]
  end

  def test_list
    recordings = [ sample_recording, sample_recording(id: 457, title: "Another Recording") ]
    stub_request(:get, "https://3.basecampapi.com/12345/projects/recordings.json")
      .with(query: { type: "Todo" })
      .to_return(status: 200, body: recordings.to_json)

    result = @account.recordings.list(type: "Todo").to_a

    assert_equal 2, result.length
    assert_equal "We won Leto!", result[0]["title"]
  end

  def test_list_with_filters
    recordings = [ sample_recording ]
    stub_request(:get, "https://3.basecampapi.com/12345/projects/recordings.json")
      .with(query: { type: "Message", bucket: "100", status: "archived" })
      .to_return(status: 200, body: recordings.to_json)

    # Generated service uses bucket as string, not array
    result = @account.recordings.list(type: "Message", bucket: "100", status: "archived").to_a

    assert_equal 1, result.length
  end

  def test_spotlight
    recording = sample_recording(id: 456)
    stub_post("/12345/recordings/456/spotlight.json", response_body: recording)

    result = @account.recordings.spotlight(recording_id: 456)

    assert_equal 456, result["id"]
    assert_equal "Message", result["type"]
  end

  def test_spotlight_rejects_ineligible_recording
    stub_post("/12345/recordings/456/spotlight.json",
              response_body: { "errors" => [ "Recording cannot be spotlighted" ] }, status: 422)

    error = assert_raises(Basecamp::ValidationError) do
      @account.recordings.spotlight(recording_id: 456)
    end
    assert_equal 422, error.http_status
  end

  def test_unspotlight
    stub_delete("/12345/recordings/456/spotlight.json")

    result = @account.recordings.unspotlight(recording_id: 456)

    assert_nil result
  end

  def test_unspotlight_surfaces_permission_error
    stub_delete("/12345/recordings/456/spotlight.json", status: 403)

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.recordings.unspotlight(recording_id: 456)
    end
    assert_equal 403, error.http_status
  end

  def test_move_to_vault
    bodies = []
    stub_request(:post, "https://3.basecampapi.com/12345/recordings/456/filing.json")
      .with { |req| bodies << JSON.parse(req.body) }
      .to_return(status: 204)

    assert_nil @account.recordings.move_to_vault(recording_id: 456, parent_id: 789)
    assert_nil @account.recordings.move_to_vault(recording_id: 456, parent_id: 789, position: 2)
    assert_equal [ { "parent_id" => 789 }, { "parent_id" => 789, "position" => 2 } ], bodies
  end

  def test_move_to_vault_surfaces_the_refusal_reason
    stub_request(:post, "https://3.basecampapi.com/12345/recordings/456/filing.json")
      .to_return(status: 422, body: { error: "Parent must not be self or descendant" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ValidationError) do
      @account.recordings.move_to_vault(recording_id: 456, parent_id: 789)
    end
    assert_equal 422, error.http_status
    assert_includes error.message, "Parent must not be self or descendant"
  end

  def test_move_to_vault_surfaces_a_bodiless_refusal
    stub_request(:post, "https://3.basecampapi.com/12345/recordings/456/filing.json")
      .to_return(status: 403, body: "")

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.recordings.move_to_vault(recording_id: 456, parent_id: 789)
    end
    assert_equal 403, error.http_status
  end

  def test_move
    body = nil
    stub_request(:post, "https://3.basecampapi.com/12345/recordings/456/moves.json")
      .with { |req| body = JSON.parse(req.body) }
      .to_return(status: 201, body: load_fixture("recordings/filing_pending.json").to_json,
                 headers: { "Content-Type" => "application/json" })

    filing = @account.recordings.move(recording_id: 456, filing_destination_id: 789)

    assert_equal({ "filing_destination_id" => 789 }, body)
    assert_equal "pending", filing["status"]
    assert_equal "Move", filing["type"]
    assert_not filing.key?("destination_recording")
  end

  def test_move_surfaces_a_refusal
    stub_request(:post, "https://3.basecampapi.com/12345/recordings/456/moves.json")
      .to_return(status: 422, body: { status: 422, error: "Unprocessable Entity" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ValidationError) do
      @account.recordings.move(recording_id: 456, filing_destination_id: 789)
    end
    assert_equal 422, error.http_status
  end

  def test_copy
    body = nil
    stub_request(:post, "https://3.basecampapi.com/12345/recordings/456/copies.json")
      .with { |req| body = JSON.parse(req.body) }
      .to_return(status: 201, body: load_fixture("recordings/filing_pending.json").merge("type" => "Copy").to_json,
                 headers: { "Content-Type" => "application/json" })

    filing = @account.recordings.copy(recording_id: 456, destination_project_id: 2085958505, include_comments: true)

    assert_equal({ "destination_project_id" => 2085958505, "include_comments" => true }, body)
    assert_equal "Copy", filing["type"]
  end

  def test_copy_is_sent_once_on_a_503
    stub = stub_request(:post, "https://3.basecampapi.com/12345/recordings/456/copies.json")
      .to_return(status: 503, body: "")

    assert_raises(Basecamp::ApiError) do
      @account.recordings.copy(recording_id: 456, filing_destination_id: 789)
    end
    assert_requested stub, times: 1
  end

  def test_get
    stub_get("/12345/recordings/1069479351.json", response_body: load_fixture("recordings/get.json"))

    recording = @account.recordings.get(recording_id: 1069479351)

    assert_equal "Message", recording["type"]
    assert_equal "Message::Board", recording["parent"]["type"]
    assert_equal 2085958499, recording["bucket"]["id"]
  end

  def test_get_dock_tool_has_no_parent
    stub_get("/12345/recordings/1069479338.json", response_body: load_fixture("recordings/get_tool.json"))

    recording = @account.recordings.get(recording_id: 1069479338)

    assert_equal "Message::Board", recording["type"]
    assert_nil recording["parent"]
    assert_equal 2085958499, recording["bucket"]["id"]
  end

  def test_get_surfaces_not_found
    stub_request(:get, "https://3.basecampapi.com/12345/recordings/9999.json").to_return(status: 404)

    assert_raises(Basecamp::NotFoundError) do
      @account.recordings.get(recording_id: 9999)
    end
  end

  def test_get_filing
    stub_request(:get, "https://3.basecampapi.com/12345/filings/4.json")
      .to_return(status: 200, body: load_fixture("recordings/filing_completed.json").to_json,
                 headers: { "Content-Type" => "application/json" })

    filing = @account.recordings.get_filing(filing_id: 4)

    assert_equal "completed", filing["status"]
    assert_equal 1069480270, filing["destination_recording"]["id"]
  end

  def test_get_filing_surfaces_not_found
    stub_request(:get, "https://3.basecampapi.com/12345/filings/4.json")
      .to_return(status: 404, body: { status: 404, error: "Not Found" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) do
      @account.recordings.get_filing(filing_id: 4)
    end
  end

  def test_archive
    stub_put("/12345/recordings/456/status/archived.json", response_body: {})

    result = @account.recordings.archive(recording_id: 456)

    assert_nil result
  end

  def test_unarchive
    stub_put("/12345/recordings/456/status/active.json", response_body: {})

    result = @account.recordings.unarchive(recording_id: 456)

    assert_nil result
  end

  def test_trash
    stub_put("/12345/recordings/456/status/trashed.json", response_body: {})

    result = @account.recordings.trash(recording_id: 456)

    assert_nil result
  end

  def test_list_backlinks
    stub_get("/12345/recordings/456/backlinks.json", response_body: load_fixture("recordings/backlinks.json"))

    todo, line = @account.recordings.list_backlinks(recording_id: 456)

    assert_equal [ "Todo", "2026-07-19T14:22:11.000Z", "Research findings" ],
      todo.values_at("type", "referenced_at", "excerpt_highlight")
    assert_not_includes todo, "ping_title"
    assert_equal [ nil, nil, "Annie B." ], line.values_at("excerpt", "excerpt_highlight", "ping_title")
  end

  def test_list_backlinks_raises_on_404
    stub_get("/12345/recordings/999/backlinks.json", response_body: "", status: 404)

    assert_raises(Basecamp::NotFoundError) { @account.recordings.list_backlinks(recording_id: 999) }
  end

  # Note: list_events() is on EventsService (spec-conformant)
  # Note: subscribe/unsubscribe/get_subscription() are on SubscriptionsService (spec-conformant)
  # Note: set_client_visibility() is on ClientVisibilityService (spec-conformant)
end
