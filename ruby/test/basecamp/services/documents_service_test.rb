# frozen_string_literal: true

# Tests for the DocumentsService.
#
# Two layers here:
#
# * the generated, spec-conformant surface — list, get, create, and
#   +replace+, which writes the whole writable state by sending an unset
#   title or content as "";
# * the hand-written composites +update+ (one PUT of the fields set) and
#   +edit+ (a GET, then a PUT of the fields its block assigned), prepended by
#   the +on_load+ hook in basecamp.rb.
#
# Basecamp keeps every field a document update leaves out (bc3#15113), so
# these tests assert on captured bodies: what is absent matters as much as
# what is sent.


require "test_helper"

class DocumentsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def sample_document(id: nil, title: nil)
    fixture = load_fixture("documents/get.json")
    fixture.merge "id" => id || fixture["id"], "title" => title || fixture["title"]
  end

  # The canonical fixture with a known title and content, so "preserved" and
  # "cleared" are distinguishable in the PUT body.
  def full_document(**overrides)
    load_fixture("documents/get.json").merge(
      "id" => 200,
      "title" => "Project Overview",
      "content" => "<div>From the store</div>"
    ).merge(overrides)
  end

  # Captures every PUT body so a test can assert the exact request count and
  # the exact bytes, not just "a PUT happened".
  def capture_put(response)
    captured = { bodies: [] }
    stub_request(:put, "#{BASE_URL}/12345/documents/200.json")
      .with { |req| captured[:bodies] << JSON.parse(req.body) }
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })
    captured
  end

  def stub_document_get_and_put(document: full_document)
    stub_get("/12345/documents/200.json", response_body: document)
    capture_put(document)
  end

  def test_list_documents
    stub_get("/12345/vaults/200/documents.json",
             response_body: [ sample_document, sample_document(id: 2, title: "Project Plan") ])

    documents = @account.documents.list(vault_id: 200).to_a

    assert_equal 2, documents.length
    assert_equal "Project Overview", documents[0]["title"]
    assert_equal "Project Plan", documents[1]["title"]
  end

  def test_get_document
    # Generated service: /documents/{id}.json
    stub_get("/12345/documents/200.json", response_body: sample_document(id: 200))

    document = @account.documents.get(document_id: 200)

    assert_equal 200, document["id"]
    assert_equal "Project Overview", document["title"]
  end

  def test_create_document
    new_document = sample_document(id: 999, title: "New Document")
    stub_post("/12345/vaults/200/documents.json", response_body: new_document)

    document = @account.documents.create(
      vault_id: 200,
      title: "New Document",
      content: "<p>Document content</p>",
      status: "active"
    )

    assert_equal 999, document["id"]
    assert_equal "New Document", document["title"]
  end

  def test_create_draft_document
    draft_document = sample_document(id: 999, title: "Draft Document")
    draft_document["status"] = "drafted"
    stub_post("/12345/vaults/200/documents.json", response_body: draft_document)

    document = @account.documents.create(
      vault_id: 200,
      title: "Draft Document",
      status: "drafted"
    )

    assert_equal "drafted", document["status"]
  end

  def test_create_with_subscriptions
    new_document = sample_document(id: 999, title: "Quiet Doc")
    stub_post("/12345/vaults/200/documents.json", response_body: new_document)

    @account.documents.create(
      vault_id: 200, title: "Quiet Doc", subscriptions: [ 111, 222 ]
    )

    assert_requested(:post, "#{BASE_URL}/12345/vaults/200/documents.json",
      body: hash_including("subscriptions" => [ 111, 222 ]))
  end

  # ---------------------------------------------------------------------
  # replace: writes the whole writable state. Every field the caller leaves
  # unset is sent cleared.
  # ---------------------------------------------------------------------

  def test_replace_sends_unset_fields_cleared_with_no_get
    captured = capture_put(full_document("title" => "Updated Title", "content" => ""))

    document = @account.documents.replace(document_id: 200, title: "Updated Title")

    assert_equal "Updated Title", document["title"]
    # One request, no read-before-write.
    assert_requested :put, "#{BASE_URL}/12345/documents/200.json", times: 1
    assert_not_requested :get, "#{BASE_URL}/12345/documents/200.json"
    assert_equal 1, captured[:bodies].length
    # The unset content goes out as "" (explicitClears), so the clear holds
    # whether or not the server clears what a body omits.
    assert_equal({ "title" => "Updated Title", "content" => "" }, captured[:bodies].first)
  end

  def test_replace_sends_an_explicit_empty_content
    captured = capture_put(full_document("content" => ""))

    @account.documents.replace(document_id: 200, title: "Updated Title", content: "")

    # "" survives compact_params (which strips only nil), so a caller who
    # states the clear gets a present-and-empty key, never JSON null.
    assert_equal({ "title" => "Updated Title", "content" => "" }, captured[:bodies].first)
  end

  def test_replace_fills_an_unset_title_beside_a_set_content
    captured = capture_put(full_document)

    @account.documents.replace(document_id: 200, content: "<p>Body</p>")

    assert_equal({ "content" => "<p>Body</p>", "title" => "" }, captured[:bodies].first)
  end

  # Neither member is required, so a replace that sets neither has nothing to
  # fill against: the body goes out empty, as before, and the server's 400 for
  # it stands rather than becoming a write that clears both.
  def test_replace_with_no_member_set_sends_an_empty_body
    captured = capture_put(full_document)

    @account.documents.replace(document_id: 200)

    assert_equal({}, captured[:bodies].first)
  end

  def test_replace_with_only_a_content_version_clears_nothing
    captured = capture_put(full_document)

    @account.documents.replace(document_id: 200, content_version: "1")

    assert_equal({ "content_version" => "1" }, captured[:bodies].first)
  end

  # ---------------------------------------------------------------------
  # update / edit
  # ---------------------------------------------------------------------

  def test_update_is_one_put_of_the_set_fields_alone
    captured = capture_put(full_document("title" => "Q3 Plan"))

    result = @account.documents.update(document_id: 200, title: "Q3 Plan")

    assert_equal "Q3 Plan", result["title"]
    assert_equal [ { "title" => "Q3 Plan" } ], captured[:bodies]
    assert_not_requested :get, "#{BASE_URL}/12345/documents/200.json"
  end

  def test_update_sends_explicit_empties_as_given
    captured = capture_put(full_document)

    @account.documents.update(document_id: 200, title: "", content: "")

    assert_equal [ { "title" => "", "content" => "" } ], captured[:bodies]
  end

  def test_update_with_nothing_set_sends_an_empty_body
    captured = capture_put(full_document)

    @account.documents.update(document_id: 200)

    assert_equal [ {} ], captured[:bodies]
  end

  def test_update_hooks_observe_the_replace_alone
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    capture_put(full_document)

    account.documents.update(document_id: 200, title: "observed")

    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[documents replace] ], starts.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  def test_edit_sends_only_the_assigned_fields
    captured = stub_document_get_and_put

    result = @account.documents.edit(document_id: 200) do |doc|
      assert_equal "Project Overview", doc.title
      assert_equal "<div>From the store</div>", doc.content
      doc.title = "🚨 #{doc.title}"
    end

    assert_equal 200, result["id"]
    assert_equal [ { "title" => "🚨 Project Overview", "content_version" => "1069479400" } ], captured[:bodies]
  end

  def test_edit_sends_an_assignment_of_the_value_already_held
    captured = stub_document_get_and_put

    @account.documents.edit(document_id: 200) { |doc| doc.content = doc.content }

    assert_equal [ { "content" => "<div>From the store</div>", "content_version" => "1069479400" } ], captured[:bodies]
  end

  def test_edit_clears_present_and_empty
    captured = stub_document_get_and_put

    @account.documents.edit(document_id: 200) do |doc|
      doc.content = ""
      doc.title = nil
    end

    assert_equal [ { "title" => "", "content" => "", "content_version" => "1069479400" } ], captured[:bodies]
  end

  def test_edit_that_assigns_nothing_sends_no_put_and_returns_the_read
    captured = stub_document_get_and_put

    result = @account.documents.edit(document_id: 200) { |doc| doc.title }

    assert_equal "Project Overview", result["title"]
    assert_empty captured[:bodies]
  end

  def test_edit_block_error_aborts_without_put
    captured = stub_document_get_and_put

    assert_raises(RuntimeError) do
      @account.documents.edit(document_id: 200) do |doc|
        doc.title = "never sent"
        raise "boom"
      end
    end

    assert_empty captured[:bodies]
  end

  def test_edit_requires_a_block
    assert_raises(ArgumentError) { @account.documents.edit(document_id: 200) }
  end

  def test_edit_sends_a_field_changed_in_place
    captured = stub_document_get_and_put
    seeded = nil

    @account.documents.edit(document_id: 200) do |doc|
      seeded = doc.content.dup
      doc.content << "<p>more</p>"
    end

    assert_equal [ { "content" => "#{seeded}<p>more</p>", "content_version" => "1069479400" } ], captured[:bodies]
  end

  def test_edit_hooks_observe_get_then_replace
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    stub_document_get_and_put

    account.documents.edit(document_id: 200) { |doc| doc.title = "observed" }

    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[documents get], %w[documents replace] ], \
                 starts.map { |e| [ e[:info].service, e[:info].operation ] }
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

  def test_update_and_replace_send_the_content_version_given
    captured = capture_put(full_document)

    @account.documents.update(document_id: 200, content: "new", content_version: "1")
    @account.documents.update(document_id: 200, content: "new")
    @account.documents.replace(document_id: 200, title: "T", content_version: "1")

    assert_equal [
      { "content" => "new", "content_version" => "1" },
      { "content" => "new" },
      { "title" => "T", "content" => "", "content_version" => "1" }
    ], captured[:bodies]
    assert_not_requested :get, "#{BASE_URL}/12345/documents/200.json"
  end

  def test_a_stale_update_is_refused_with_the_version_basecamp_holds_now
    stub_stale_put

    error = assert_raises(Basecamp::ContentVersionConflictError) do
      @account.documents.update(document_id: 200, content: "new", content_version: "1")
    end

    assert_equal "1069479412", error.content_version
    assert_equal [ "api_error", 409, false ], [ error.code, error.http_status, error.retryable ]
    assert_requested :put, "#{BASE_URL}/12345/documents/200.json", times: 1
  end

  def test_an_edit_saved_between_the_read_and_the_write_is_not_overwritten
    stub_get("/12345/documents/200.json", response_body: full_document)
    stub_stale_put

    assert_raises(Basecamp::ContentVersionConflictError) do
      @account.documents.edit(document_id: 200) { |doc| doc.title = "New" }
    end

    assert_requested :get, "#{BASE_URL}/12345/documents/200.json", times: 1
    assert_requested :put, "#{BASE_URL}/12345/documents/200.json", times: 1,
      body: { "title" => "New", "content_version" => "1069479400" }
  end

  def test_a_conflict_naming_no_version_stays_a_plain_api_error
    [ '{"error":"Someone is editing"}', '{"content_version":""}', '{"content_version":12}', "[]", "nope", "" ].each do |body|
      stub_stale_put(body: body)

      error = assert_raises(Basecamp::ApiError) { @account.documents.update(document_id: 200, content: "new") }

      assert_instance_of Basecamp::ApiError, error
      assert_equal 409, error.http_status
      assert_instance_of Basecamp::ApiError, Basecamp.error_from_response(409, body)
    end
  end

  private

  def stub_stale_put(body: { error: "It changed.", content_version: "1069479412" }.to_json)
    stub_request(:put, "#{BASE_URL}/12345/documents/200.json")
      .to_return(status: 409, body: body, headers: { "Content-Type" => "application/json" })
  end
end
