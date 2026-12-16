# frozen_string_literal: true

# Tests for the TodosService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - Single-resource paths carry .json (get, update, trash)
# - No client-side validation (API validates)

require "test_helper"

class TodosServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_list_todos
    stub_get("/12345/todolists/200/todos.json",
             response_body: [ sample_todo, sample_todo(id: 789, content: "Another todo") ])

    todos = @account.todos.list(todolist_id: 200).to_a

    assert_equal 2, todos.length
    assert_equal "Test todo", todos[0]["content"]
  end

  def test_list_todos_with_completed_filter
    stub_request(:get, "https://3.basecampapi.com/12345/todolists/200/todos.json")
      .with(query: { completed: "true" })
      .to_return(status: 200, body: [ sample_todo ].to_json)

    todos = @account.todos.list(todolist_id: 200, completed: true).to_a

    assert_equal 1, todos.length
  end

  def test_get_todo
    # Generated service: /todos/{id}.json
    stub_get("/12345/todos/456.json", response_body: sample_todo)

    todo = @account.todos.get(todo_id: 456)

    assert_equal 456, todo["id"]
    assert_equal "Test todo", todo["content"]
  end

  def test_create_todo
    new_todo = sample_todo(id: 999, content: "New task")
    stub_post("/12345/todolists/200/todos.json", response_body: new_todo)

    todo = @account.todos.create(
      todolist_id: 200,
      content: "New task",
      assignee_ids: [ 1, 2 ]
    )

    assert_equal 999, todo["id"]
    assert_equal "New task", todo["content"]
  end

  def test_create_todoset_todo_creates_a_loose_todo
    new_todo = sample_todo(id: 1000, content: "Loose task")
    stub_post("/12345/buckets/2/todosets/9/todos.json", response_body: new_todo)

    todo = @account.todos.create_todoset_todo(
      bucket_id: 2,
      todoset_id: 9,
      content: "Loose task",
      assignee_ids: [ 1, 2 ]
    )

    assert_equal 1000, todo["id"]
    assert_equal "Loose task", todo["content"]
    assert_requested(:post, "https://3.basecampapi.com/12345/buckets/2/todosets/9/todos.json") do |req|
      body = JSON.parse(req.body)
      body["content"] == "Loose task" && body["assignee_ids"] == [ 1, 2 ]
    end
  end

  def test_create_todoset_todo_raises_validation_error_on_422
    stub_request(:post, "https://3.basecampapi.com/12345/buckets/2/todosets/9/todos.json")
      .to_return(
        status: 422,
        body: { "error" => "Content can't be blank" }.to_json,
        headers: { "Content-Type" => "application/json" }
      )

    assert_raises(Basecamp::ValidationError) do
      @account.todos.create_todoset_todo(bucket_id: 2, todoset_id: 9, content: "x")
    end
  end

  def test_list_todoset_todos_passes_status_and_completed
    stub_request(:get, "https://3.basecampapi.com/12345/buckets/2/todosets/9/todos.json?completed=true&status=archived")
      .to_return(status: 200, body: [ sample_todo(id: 1), sample_todo(id: 2) ].to_json, headers: { "Content-Type" => "application/json" })

    todos = @account.todos.list_todoset_todos(bucket_id: 2, todoset_id: 9, status: "archived", completed: true).to_a

    assert_equal [ 1, 2 ], todos.map { |t| t["id"] }
  end

  def test_list_todoset_todos_raises_not_found
    stub_request(:get, "https://3.basecampapi.com/12345/buckets/2/todosets/9/todos.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) do
      @account.todos.list_todoset_todos(bucket_id: 2, todoset_id: 9).to_a
    end
  end

  def full_todo(id: 456, **overrides)
    sample_todo(id: id).merge(
      "description" => "<p>From the store</p>",
      "due_on" => "2024-03-01",
      "starts_on" => "2024-02-01",
      "assignees" => [ { "id" => 100, "name" => "Jane Doe" } ],
      "completion_subscribers" => [ { "id" => 555, "name" => "Sub Scriber" } ]
    ).merge(overrides)
  end

  def stub_todo_get_and_put(todo: full_todo)
    captured = {}
    stub_get("/12345/todos/456.json", response_body: todo)
    stub_request(:put, "https://3.basecampapi.com/12345/todos/456.json")
      .with { |req| captured[:body] = JSON.parse(req.body) }
      .to_return(status: 200, body: todo.to_json, headers: { "Content-Type" => "application/json" })
    captured
  end

  def test_update_merges_unset_fields
    captured = stub_todo_get_and_put

    todo = @account.todos.update(todo_id: 456, content: "Updated content")

    assert_equal 456, todo["id"]
    body = captured[:body]
    assert_equal "Updated content", body["content"]
    assert_equal "<p>From the store</p>", body["description"]
    assert_equal "2024-03-01", body["due_on"]
    assert_equal "2024-02-01", body["starts_on"]
    assert_equal [ 100 ], body["assignee_ids"]
    assert_equal [ 555 ], body["completion_subscriber_ids"]
    assert_not_includes body.keys, "notify"
  end

  def test_update_explicit_empty_array_clears
    captured = stub_todo_get_and_put

    @account.todos.update(todo_id: 456, assignee_ids: [])

    body = captured[:body]
    assert_equal [], body["assignee_ids"]
    assert_equal [ 555 ], body["completion_subscriber_ids"]
    assert_equal "Test todo", body["content"]
  end

  def test_update_notify_only_when_true
    captured = stub_todo_get_and_put

    @account.todos.update(todo_id: 456, content: "ping", notify: true)

    assert_equal true, captured[:body]["notify"]
  end

  def test_update_hooks_observe_get_then_replace
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    stub_todo_get_and_put

    account.todos.update(todo_id: 456, content: "observed")

    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[todos get], %w[todos replace] ], \
                 starts.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  def test_edit_puts_full_state_back
    captured = stub_todo_get_and_put

    todo = @account.todos.edit(todo_id: 456) do |t|
      assert_equal "Test todo", t.content
      t.content = "🚨 #{t.content}"
    end

    assert_equal 456, todo["id"]
    body = captured[:body]
    assert_equal "🚨 Test todo", body["content"]
    assert_equal "<p>From the store</p>", body["description"]
    assert_equal [ 100 ], body["assignee_ids"]
  end

  def test_edit_clears_date_explicitly
    captured = stub_todo_get_and_put

    @account.todos.edit(todo_id: 456) do |t|
      assert_equal "2024-03-01", t.due_on
      t.due_on = ""
    end

    body = captured[:body]
    # Sent as "", not left off the wire, so the clear holds on a server that
    # keeps what a body omits.
    assert_equal "", body.fetch("due_on")
    # Clearing the due date clears the start date too: Basecamp stores no
    # start without a due date.
    assert_equal "", body.fetch("starts_on")
    assert_equal "Test todo", body["content"]
  end

  def repeating_todo(**overrides)
    full_todo(
      "repetition_schedule" => {
        "frequency" => "every_week", "days" => [ 4 ], "hour" => 0, "minute" => 0,
        "week_instance" => nil, "week_interval" => nil, "month_interval" => nil,
        "start_date" => "2024-02-01", "end_date" => nil, "duration" => nil
      },
      **overrides
    )
  end

  def test_update_keeps_repetition_schedule_unless_set
    captured = stub_todo_get_and_put(todo: repeating_todo)

    @account.todos.update(todo_id: 456, content: "Renamed")

    body = captured[:body]
    assert_not_includes body.keys, "repetition_schedule_attributes"
    assert_not_includes body.keys, "repetition_schedule"
    assert_equal "Renamed", body["content"]
  end

  def test_update_sends_repetition_schedule_when_set
    captured = stub_todo_get_and_put(todo: repeating_todo)
    schedule = { "schedule" => { "frequency" => "every_month", "month_interval" => 2 }, "repeats_until" => "2025-01-01" }

    @account.todos.update(todo_id: 456, repetition_schedule_attributes: schedule)

    assert_equal schedule, captured[:body]["repetition_schedule_attributes"]
  end

  def test_update_blank_frequency_stops_repetition
    captured = stub_todo_get_and_put(todo: repeating_todo)

    @account.todos.update(todo_id: 456, repetition_schedule_attributes: { "schedule" => { "frequency" => "" } })

    assert_equal({ "schedule" => { "frequency" => "" } }, captured[:body]["repetition_schedule_attributes"])
  end

  def test_update_leaves_a_schedules_nil_members_out
    captured = stub_todo_get_and_put(todo: repeating_todo)

    @account.todos.update(todo_id: 456, repetition_schedule_attributes: {
      "schedule" => { "frequency" => "", "days" => nil }, "repeats_until" => nil
    })

    assert_equal({ "schedule" => { "frequency" => "" } }, captured[:body]["repetition_schedule_attributes"])
  end

  def test_update_typed_blank_frequency_stops_repetition
    captured = stub_todo_get_and_put(todo: repeating_todo)
    attrs = Basecamp::Types::TodoRepetitionScheduleAttributes.new("schedule" => { "frequency" => "" })

    @account.todos.update(todo_id: 456, repetition_schedule_attributes: attrs)

    assert_equal({ "schedule" => { "frequency" => "" } }, captured[:body]["repetition_schedule_attributes"])
  end

  def test_edit_repetition_schedule_is_write_only
    captured = stub_todo_get_and_put(todo: repeating_todo)

    @account.todos.edit(todo_id: 456) do |t|
      assert_nil t.repetition_schedule_attributes
      t.content = "Renamed"
    end

    assert_not_includes captured[:body].keys, "repetition_schedule_attributes"
  end

  def test_edit_sends_repetition_schedule_when_set
    captured = stub_todo_get_and_put(todo: repeating_todo)

    @account.todos.edit(todo_id: 456) do |t|
      t.repetition_schedule_attributes = { "schedule" => { "frequency" => "" } }
    end

    assert_equal({ "schedule" => { "frequency" => "" } }, captured[:body]["repetition_schedule_attributes"])
  end

  def test_update_clearing_due_on_clears_starts_on
    captured = stub_todo_get_and_put

    @account.todos.update(todo_id: 456, due_on: "")

    body = captured[:body]
    assert_equal "", body.fetch("due_on")
    assert_equal "", body.fetch("starts_on")
  end

  def test_update_starts_on_without_due_date_becomes_due_on
    captured = stub_todo_get_and_put(todo: full_todo("due_on" => nil, "starts_on" => nil))

    @account.todos.update(todo_id: 456, starts_on: "2024-04-01")

    body = captured[:body]
    assert_equal "2024-04-01", body["starts_on"]
    assert_equal "2024-04-01", body["due_on"]
  end

  def test_update_clearing_only_starts_on_keeps_due_on
    captured = stub_todo_get_and_put

    @account.todos.update(todo_id: 456, starts_on: "")

    body = captured[:body]
    assert_equal "2024-03-01", body["due_on"]
    assert_equal "", body.fetch("starts_on")
  end

  def test_edit_starts_on_without_due_date_becomes_due_on
    captured = stub_todo_get_and_put(todo: full_todo("due_on" => nil, "starts_on" => nil))

    @account.todos.edit(todo_id: 456) { |t| t.starts_on = "2024-04-01" }

    body = captured[:body]
    assert_equal "2024-04-01", body["starts_on"]
    assert_equal "2024-04-01", body["due_on"]
  end

  def test_edit_nil_due_on_clears_starts_on
    captured = stub_todo_get_and_put

    @account.todos.edit(todo_id: 456) { |t| t.due_on = nil }

    body = captured[:body]
    # A nil the block assigns is a clear, sent as "" and never as null.
    assert_equal "", body.fetch("due_on")
    assert_equal "", body.fetch("starts_on")
  end

  def test_get_todo_decodes_repetition_schedule
    stub_get("/12345/todos/456.json", response_body: repeating_todo)

    todo = @account.todos.get(todo_id: 456)

    assert_equal "every_week", todo.dig("repetition_schedule", "frequency")
    typed = Basecamp::Types::Todo.new(todo)
    assert_kind_of Basecamp::Types::RecurrenceSchedule, typed.repetition_schedule
    assert_equal "every_week", typed.repetition_schedule.frequency
    assert_equal [ 4 ], typed.repetition_schedule.days
  end

  def test_edit_clears_description_and_ids_present_and_empty
    captured = stub_todo_get_and_put

    @account.todos.edit(todo_id: 456) do |t|
      t.description = ""
      t.assignee_ids = []
      t.completion_subscriber_ids = []
    end

    body = captured[:body]
    assert_equal "", body["description"]
    assert_equal [], body["assignee_ids"]
    assert_equal [], body["completion_subscriber_ids"]
  end

  def test_edit_block_error_aborts_without_put
    captured = stub_todo_get_and_put

    assert_raises(RuntimeError) do
      @account.todos.edit(todo_id: 456) do |t|
        t.content = "never written"
        raise "abort"
      end
    end

    assert_nil captured[:body]
  end

  def test_edit_requires_a_block
    assert_raises(ArgumentError) { @account.todos.edit(todo_id: 456) }
  end

  def test_edit_nil_id_list_raises_usage_error_without_put
    captured = stub_todo_get_and_put

    error = assert_raises(Basecamp::UsageError) do
      @account.todos.edit(todo_id: 456) { |t| t.assignee_ids = nil }
    end

    assert_match(/use \[\] to clear/, error.message)
    assert_nil captured[:body]
  end

  def test_edit_hooks_observe_get_then_replace
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    stub_todo_get_and_put

    account.todos.edit(todo_id: 456) { |t| t.content = "observed" }

    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[todos get], %w[todos replace] ], \
                 starts.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  # The raw replace PUT's body, unparsed: JSON.parse keeps the last of two
  # duplicate keys, which would hide a fill written beside the caller's value.
  def capture_replace_put
    captured = {}
    stub_request(:put, "https://3.basecampapi.com/12345/todos/456.json")
      .with { |req| captured[:raw] = req.body }
      .to_return(status: 200, body: full_todo.to_json, headers: { "Content-Type" => "application/json" })
    captured
  end

  def test_replace_sends_every_unset_clearable_field_as_cleared_with_no_get
    captured = capture_replace_put

    todo = @account.todos.replace(todo_id: 456, content: "the whole new todo")

    assert_equal 456, todo["id"]
    # Exactly this body: each explicitClears member goes out as its clear, and
    # notify (a directive) and the repetition schedule (a carve-out) stay off
    # the wire. Nothing is null.
    assert_equal({ "content" => "the whole new todo", "description" => "", "assignee_ids" => [],
                   "completion_subscriber_ids" => [], "due_on" => "", "starts_on" => "" },
                 JSON.parse(captured[:raw]))
    assert_not_requested :get, "https://3.basecampapi.com/12345/todos/456.json"
  end

  def test_replace_sends_a_lone_start_date_as_the_due_date_too
    captured = capture_replace_put

    @account.todos.replace(todo_id: 456, content: "c", starts_on: "2024-02-01")

    body = JSON.parse(captured[:raw])
    assert_equal "2024-02-01", body.fetch("starts_on")
    assert_equal "2024-02-01", body.fetch("due_on")
  end

  def test_replace_caller_set_values_win_over_the_fill
    captured = capture_replace_put

    @account.todos.replace(todo_id: 456, content: "c", description: "<p>kept</p>", assignee_ids: [ 1 ],
                           completion_subscriber_ids: [ 2 ], due_on: "2024-03-01", starts_on: "2024-02-01",
                           notify: false, repetition_schedule_attributes: { "schedule" => { "frequency" => "" } })

    raw = captured[:raw]
    assert_equal({ "content" => "c", "description" => "<p>kept</p>", "assignee_ids" => [ 1 ],
                   "completion_subscriber_ids" => [ 2 ], "notify" => false, "due_on" => "2024-03-01",
                   "starts_on" => "2024-02-01", "repetition_schedule_attributes" => { "schedule" => { "frequency" => "" } } },
                 JSON.parse(raw))
    %w[description assignee_ids completion_subscriber_ids due_on starts_on].each do |key|
      assert_equal 1, raw.scan("\"#{key}\":").length, "#{key} sent more than once"
    end
  end

  def test_replace_due_date_alone_clears_the_start_date
    captured = capture_replace_put

    @account.todos.replace(todo_id: 456, content: "c", due_on: "2024-03-01")

    body = JSON.parse(captured[:raw])
    assert_equal "2024-03-01", body.fetch("due_on")
    assert_equal "", body.fetch("starts_on")
  end

  def test_replace_explicit_empties_are_sent_as_given
    captured = capture_replace_put

    @account.todos.replace(todo_id: 456, content: "c", due_on: "", starts_on: "2024-02-01", assignee_ids: [])

    body = JSON.parse(captured[:raw])
    # A caller's "" due date is set, so the start-date default doesn't apply.
    assert_equal "", body.fetch("due_on")
    assert_equal [], body.fetch("assignee_ids")
  end

  def test_edit_nil_description_is_sent_as_empty
    captured = stub_todo_get_and_put

    @account.todos.edit(todo_id: 456) { |t| t.description = nil }

    assert_equal "", captured[:body].fetch("description")
  end

  def test_complete_todo
    stub_post("/12345/todos/456/completion.json", response_body: {}, status: 204)

    result = @account.todos.complete(todo_id: 456)

    assert_nil result
  end

  def test_uncomplete_todo
    stub_delete("/12345/todos/456/completion.json")

    result = @account.todos.uncomplete(todo_id: 456)

    assert_nil result
  end

  def test_reposition_todo
    stub_put("/12345/todos/456/position.json", response_body: {})

    result = @account.todos.reposition(todo_id: 456, position: 3)

    assert_nil result
  end

  # The typed decode (Basecamp::Types::Todo → RichTextAttachment) carries the
  # rich-text description's inline files. Pixel dimensions arrive float-spelled
  # (1024.0) for images and null for non-image blobs; parse_integer decodes
  # both faithfully — 1024.0 → 1024 (to_i) and null → nil. This is a
  # decode-only assertion: re-encoding a nil dimension is out of scope here,
  # since to_h calls .compact and drops the nil key (an SDK-wide encoder
  # behavior documented in SPEC.md §10 Type Fidelity).
  def test_description_attachment_dimensions_decode
    todo = Basecamp::Types::Todo.new(
      "id" => 456,
      "content" => "Buy milk",
      "description_attachments" => [
        {
          "id" => 1_069_480_000, "sgid" => "BAh-img", "filename" => "leto-schematic.png",
          "content_type" => "image/png", "byte_size" => 284_111,
          "download_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/img/download/leto-schematic.png",
          "width" => 1024.0, "height" => 768, "previewable" => true,
          "preview_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/img/previews/leto-schematic.png",
          "thumbnail_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/img/thumbnails/leto-schematic.png"
        },
        {
          "id" => 1_069_480_001, "sgid" => "BAh-pdf", "filename" => "leto-spec.pdf",
          "content_type" => "application/pdf", "byte_size" => 1_048_576,
          "download_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/pdf/download/leto-spec.pdf",
          "width" => nil, "height" => nil, "previewable" => false,
          "preview_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/pdf/previews/leto-spec.pdf",
          "thumbnail_url" => "https://3.basecampapi.com/12345/buckets/1/blobs/pdf/thumbnails/leto-spec.pdf"
        }
      ]
    )

    image, pdf = todo.description_attachments

    # Float-spelled 1024.0 decodes to the integer 1024.
    assert_equal 1024, image.width
    assert_equal 768, image.height
    assert_equal "image/png", image.content_type

    # null dimensions decode to nil (not a sentinel 0).
    assert_nil pdf.width
    assert_nil pdf.height
  end

  # --- #576: a malformed GET field must never reach the full-replace PUT ------
  #
  # `update`/`edit` GET the todo, read each writable field, and PUT the FULL
  # representation back, so every value read is written -- including one the
  # caller never mentioned. Ruby's `||` treats only nil and false as falsy, so
  # the old `todo["content"] || ""` ERASED the field on `false` and passed
  # arrays, hashes, numbers and `true` straight through to be written verbatim.
  # There is no typed decoder between the GET and the read: the generated `get`
  # returns a raw Hash.
  #
  # The assertion that matters is the ORDERING -- assert_not_requested :put. A
  # guard that fires after the PUT has already lost the field.
  MALFORMED_VALUES = [ false, 0, [], {}, 42, true, [ "x" ], { "a" => 1 } ].freeze
  WRITABLE_STRINGS = %w[content description due_on starts_on].freeze
  ID_LIST_FIELDS = %w[assignees completion_subscribers].freeze

  # The response key each id list is read from, and the request key it is
  # written back to.
  ID_LIST_BODY_KEYS = { "assignees" => "assignee_ids",
                        "completion_subscribers" => "completion_subscriber_ids" }.freeze

  # A legacy start date with no due date is dropped, but it is still validated first.
  def test_update_refuses_a_malformed_start_date_on_an_undated_todo
    stub_todo_get_and_put(todo: full_todo("due_on" => nil, "starts_on" => []))

    assert_raises(Basecamp::ApiError) do
      @account.todos.update(todo_id: 456, content: "New title")
    end

    assert_not_requested :put, "#{BASE_URL}/12345/todos/456.json"
  end

  WRITABLE_STRINGS.each do |field|
    MALFORMED_VALUES.each do |malformed|
      define_method("test_update_refuses_a_malformed_#{field}_#{malformed.inspect}") do
        stub_todo_get_and_put(todo: full_todo(field => malformed))

        error = assert_raises(Basecamp::ApiError) do
          @account.todos.update(todo_id: 456, content: "New title")
        end

        assert_includes error.message, "Todo field \"#{field}\" is not a string"
        # api_error, not usage: the value arrived in a successful response.
        assert_equal Basecamp::ErrorCode::API, error.code
        assert_requested :get, "#{BASE_URL}/12345/todos/456.json", times: 1
        assert_not_requested :put, "#{BASE_URL}/12345/todos/456.json"
      end
    end

    define_method("test_edit_refuses_a_malformed_#{field}_before_writing") do
      stub_todo_get_and_put(todo: full_todo(field => 42))

      assert_raises(Basecamp::ApiError) do
        @account.todos.edit(todo_id: 456) { |t| t.content = "New title" }
      end

      assert_not_requested :put, "#{BASE_URL}/12345/todos/456.json"
    end

    # The other half of the rule: missing and nil are not malformed, they are
    # empty. The call overlays an id list rather than a string so that no
    # writable string under test is overwritten by the caller.
    define_method("test_missing_#{field}_stays_genuinely_empty") do
      # Basecamp never stores a start date without a due date, so a read with
      # no due date carries no start date either (SPEC.md §5 Dates).
      todo = full_todo.except(field)
      todo = todo.except("starts_on") if field == "due_on"
      captured = stub_todo_get_and_put(todo: todo)

      @account.todos.update(todo_id: 456, assignee_ids: [ 100 ])

      # Dates included: an empty date is sent as "", which Basecamp stores as
      # it stores omission, so the clear doesn't depend on omission clearing.
      assert_equal "", captured[:body].fetch(field)
    end

    define_method("test_nil_#{field}_stays_genuinely_empty") do
      todo = full_todo(field => nil)
      todo = todo.except("starts_on") if field == "due_on"
      captured = stub_todo_get_and_put(todo: todo)

      @account.todos.update(todo_id: 456, assignee_ids: [ 100 ])

      assert_equal "", captured[:body].fetch(field)
    end
  end

  ID_LIST_FIELDS.each do |field|
    (MALFORMED_VALUES - [ [], [ "x" ] ]).each do |malformed|
      define_method("test_update_refuses_a_non_array_#{field}_#{malformed.inspect}") do
        stub_todo_get_and_put(todo: full_todo(field => malformed))

        error = assert_raises(Basecamp::ApiError) do
          @account.todos.update(todo_id: 456, content: "New title")
        end

        assert_includes error.message, "Todo field \"#{field}\" is not an array"
        assert_not_requested :put, "#{BASE_URL}/12345/todos/456.json"
      end
    end

    define_method("test_update_refuses_a_non_object_#{field}_element") do
      stub_todo_get_and_put(todo: full_todo(field => [ "nope" ]))

      error = assert_raises(Basecamp::ApiError) do
        @account.todos.update(todo_id: 456, content: "New title")
      end

      assert_includes error.message, "Todo field \"#{field}\"[0] is not an object"
      assert_not_requested :put, "#{BASE_URL}/12345/todos/456.json"
    end

    # The id lists are resent in full, so a float, boolean, null or
    # out-of-int64 id would be written as the complete assignee set. A STRING is
    # not in this list and must not be: the reference decodes a person id
    # flexibly, so it reads one — see the acceptance cases below.
    #
    # Refused at the READ, as in the reference: GetTodo decodes these ids as
    # FlexibleInt64 (Basecamp::PersonIdSites) before the merge-safe guard sees
    # the body, so the message names the read rather than the field.
    [ 10.5, 10.0, nil, true, [], {}, 2**63, -(2**63) - 1, "9223372036854775808" ].each do |bad_id|
      define_method("test_update_refuses_a_non_person_#{field}_id_#{bad_id.inspect}") do
        stub_todo_get_and_put(todo: full_todo(field => [ { "id" => bad_id, "name" => "Jane" } ]))

        error = assert_raises(Basecamp::ApiError) do
          @account.todos.update(todo_id: 456, content: "New title")
        end

        assert_includes error.message, "GetTodo returned a person id at #{field}"
        assert_not_requested :put, "#{BASE_URL}/12345/todos/456.json"
      end
    end

    # The other half of the same guard. Measured through the reference's own
    # todos Update composite: Person#id is the one field the generated model
    # decodes flexibly, and fieldsFromTodo appends what that produced with no
    # filter at all. These ids reach the guard exactly as BC3 sent them whenever
    # the pre-decode normalizer did not find the person first, and which people
    # it finds is the walk's rule, not the guard's: 3 of 7 `assignees` people in
    # spec/fixtures omit the `personable_type` marker it keys on.
    { "1049715914" => 1049715914,          # the live case: a bare numeric string
      "007" => 7,                          # ParseInt takes leading zeros at base 10
      "-5" => -5,
      "+5" => 5,                           # ...and a leading plus, which /\A-?\d+\z/ does not
      "9223372036854775807" => (2**63) - 1,
      "-9223372036854775808" => -(2**63),
      "basecamp" => 0,                     # the LocalPerson sentinel, read as the system actor
      "" => 0,
      " 12" => 0,                          # Go trims nothing; Integer(" 12") would say 12
      "0x10" => 0,                         # ...and would say 16 here
      "010" => 10,                         # ...and 8 here: not a refusal, a different PERSON
      "12.0" => 0,
      "1_0" => 0,
      "\uFF17" => 0 }.each do |raw, expected|                # fullwidth seven
      define_method("test_update_reads_the_#{field}_id_#{raw.inspect}_as_the_reference_does") do
        captured = stub_todo_get_and_put(todo: full_todo(field => [ { "id" => raw, "name" => "Jane" } ]))

        @account.todos.update(todo_id: 456, content: "New title")

        assert_equal [ expected ], captured[:body][ID_LIST_BODY_KEYS.fetch(field)]
      end
    end

    # An ABSENT id is the zero value with no error, while a NULL one fails the
    # read: the reference's flexible decoder is only called for a value that is
    # there, and its number path turns a JSON null into ParseInt(""), which
    # fails. A null ELEMENT decodes to the zero Person, id and all.
    { "an element with no id" => [ { "name" => "Jane" } ],
      "a null element" => [ nil ] }.each do |label, people|
      define_method("test_update_writes_back_#{label.tr(" ", "_")}_in_#{field}_as_zero") do
        captured = stub_todo_get_and_put(todo: full_todo(field => people))

        @account.todos.update(todo_id: 456, content: "New title")

        assert_equal [ 0 ], captured[:body][ID_LIST_BODY_KEYS.fetch(field)]
      end
    end
  end

  # One level up from the field guards: a successful GET can return a scalar,
  # an Array or nil, and `body["content"]` would raise a raw TypeError instead
  # of the documented statusless api_error.
  [ 42, "nope", nil, [ "a" ], true ].each do |body|
    define_method("test_update_refuses_a_non_object_response_body_#{body.inspect}") do
      # stub_get passes Strings through verbatim, so encode first.
      stub_get("/12345/todos/456.json", response_body: body.to_json)
      stub_request(:put, "#{BASE_URL}/12345/todos/456.json")
        .to_return(status: 200, body: full_todo.to_json, headers: { "Content-Type" => "application/json" })

      error = assert_raises(Basecamp::ApiError) do
        @account.todos.update(todo_id: 456, content: "New title")
      end

      assert_includes error.message, "GetTodo returned"
      assert_not_requested :put, "#{BASE_URL}/12345/todos/456.json"
    end
  end

  # SPEC section 9 caps error messages at 500 bytes; the malformed value is
  # interpolated into one, so the cap has to survive a huge body.
  def test_malformed_message_is_capped
    stub_todo_get_and_put(todo: full_todo("description" => [ "x" ] * 50_000))

    error = assert_raises(Basecamp::ApiError) do
      @account.todos.update(todo_id: 456, content: "New title")
    end

    assert_operator error.message.bytesize, :<=, 500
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
