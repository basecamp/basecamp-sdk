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

  # Stubs the PUT and captures its raw body, unparsed: JSON.parse keeps the
  # last of two duplicate keys.
  def capture_put(todo: full_todo)
    captured = {}
    stub_request(:put, "https://3.basecampapi.com/12345/todos/456.json")
      .with { |req| captured[:raw] = req.body }
      .to_return(status: 200, body: todo.to_json, headers: { "Content-Type" => "application/json" })
    captured
  end

  def stub_todo_get_and_put(todo: full_todo)
    stub_get("/12345/todos/456.json", response_body: todo)
    capture_put(todo: todo)
  end

  def put_body(captured)
    JSON.parse(captured.fetch(:raw))
  end

  # --- update: one PUT of exactly the fields set --------------------------

  def test_update_is_one_put_of_the_set_fields_alone
    captured = capture_put

    todo = @account.todos.update(todo_id: 456, content: "Updated content")

    assert_equal 456, todo["id"]
    assert_equal({ "content" => "Updated content" }, put_body(captured))
    assert_not_requested :get, "https://3.basecampapi.com/12345/todos/456.json"
  end

  def test_update_sends_explicit_empties_as_given
    captured = capture_put

    @account.todos.update(todo_id: 456, description: "", assignee_ids: [], due_on: "")

    assert_equal({ "description" => "", "assignee_ids" => [], "due_on" => "" }, put_body(captured))
  end

  def test_update_sends_a_lone_start_date_alone
    captured = capture_put

    @account.todos.update(todo_id: 456, starts_on: "2024-02-01")

    # Basecamp fills an empty due date from the start date itself.
    assert_equal({ "starts_on" => "2024-02-01" }, put_body(captured))
  end

  def test_update_sends_notify_only_when_true
    captured = capture_put
    @account.todos.update(todo_id: 456, content: "ping", notify: true)
    assert_equal({ "content" => "ping", "notify" => true }, put_body(captured))

    captured = capture_put
    @account.todos.update(todo_id: 456, content: "quiet", notify: false)
    assert_equal({ "content" => "quiet" }, put_body(captured))
  end

  def test_update_with_nothing_set_sends_an_empty_body
    captured = capture_put

    @account.todos.update(todo_id: 456)

    assert_equal({}, put_body(captured))
  end

  def test_update_sends_a_set_repetition_schedule_verbatim
    captured = capture_put
    schedule = { "schedule" => { "frequency" => "every_week" }, "repeats_until" => "2024-06-30" }

    @account.todos.update(todo_id: 456, repetition_schedule_attributes: schedule)

    assert_equal({ "repetition_schedule_attributes" => schedule }, put_body(captured))
  end

  def test_update_leaves_a_schedules_nil_members_out
    captured = capture_put

    @account.todos.update(todo_id: 456, repetition_schedule_attributes: {
      "schedule" => { "frequency" => "", "days" => nil }, "repeats_until" => nil
    })

    assert_equal({ "repetition_schedule_attributes" => { "schedule" => { "frequency" => "" } } }, put_body(captured))
  end

  def test_update_typed_blank_frequency_stops_repetition
    captured = capture_put
    attributes = Basecamp::Types::TodoRepetitionScheduleAttributes.new(
      "schedule" => { "frequency" => "" }
    )

    @account.todos.update(todo_id: 456, repetition_schedule_attributes: attributes)

    assert_equal({ "frequency" => "" }, put_body(captured).dig("repetition_schedule_attributes", "schedule"))
  end

  def test_update_hooks_observe_the_replace_alone
    events = []
    account = create_account_client(account_id: "12345", hooks: TrackingHooks.new(events))
    capture_put

    account.todos.update(todo_id: 456, content: "observed")

    starts = events.select { |e| e[:event] == :on_operation_start }
    assert_equal [ %w[todos replace] ], starts.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  def test_the_partial_sibling_is_private
    assert_includes Basecamp::Services::TodosService.private_instance_methods, :replace_partial
    assert_raises(NoMethodError) { @account.todos.replace_partial(todo_id: 456, content: "x") }
  end

  # --- edit: a GET, then a PUT of what the block assigned ------------------

  def test_edit_sends_only_the_assigned_fields
    captured = stub_todo_get_and_put

    todo = @account.todos.edit(todo_id: 456) do |t|
      assert_equal "Test todo", t.content
      assert_equal [ 100 ], t.assignee_ids
      assert_equal [ 555 ], t.completion_subscriber_ids
      assert_equal "2024-03-01", t.due_on
      t.content = "🚨 #{t.content}"
    end

    assert_equal 456, todo["id"]
    assert_equal({ "content" => "🚨 Test todo" }, put_body(captured))
  end

  def test_edit_seeds_null_text_as_an_empty_string
    captured = stub_todo_get_and_put(todo: full_todo.merge("starts_on" => nil, "description" => nil))

    @account.todos.edit(todo_id: 456) do |t|
      assert_equal "", t.starts_on
      assert_empty t.description
      t.content = "x" if t.starts_on.empty?
    end

    assert_equal({ "content" => "x" }, put_body(captured))
  end

  def test_edit_seeds_null_and_id_less_people_as_zero
    todo = full_todo.merge("assignees" => [ nil, { "name" => "No Id" }, { "id" => 100 } ], "completion_subscribers" => [ nil ])
    captured = stub_todo_get_and_put(todo: todo)

    @account.todos.edit(todo_id: 456) do |t|
      assert_equal [ 0, 0, 100 ], t.assignee_ids
      t.assignee_ids = t.assignee_ids + [ 7 ]
      t.completion_subscriber_ids = t.completion_subscriber_ids
    end

    assert_equal({ "assignee_ids" => [ 0, 0, 100, 7 ], "completion_subscriber_ids" => [ 0 ] }, put_body(captured))
  end

  def test_edit_sends_an_assignment_of_the_value_already_held
    captured = stub_todo_get_and_put

    @account.todos.edit(todo_id: 456) do |t|
      t.description = t.description
      t.assignee_ids = t.assignee_ids
    end

    assert_equal({ "description" => "<p>From the store</p>", "assignee_ids" => [ 100 ] }, put_body(captured))
  end

  def test_edit_tracks_assignment_through_index_writes
    captured = stub_todo_get_and_put

    @account.todos.edit(todo_id: 456) do |t|
      t[:due_on] = "2024-04-01"
      t["starts_on"] = "2024-03-15"
    end

    assert_equal({ "due_on" => "2024-04-01", "starts_on" => "2024-03-15" }, put_body(captured))
  end

  def test_edit_clears_present_and_empty
    captured = stub_todo_get_and_put

    @account.todos.edit(todo_id: 456) do |t|
      t.description = ""
      t.assignee_ids = []
      t.due_on = nil
    end

    assert_equal({ "description" => "", "assignee_ids" => [], "due_on" => "" }, put_body(captured))
  end

  def test_edit_that_assigns_nothing_sends_no_put_and_returns_the_read
    stub_get("/12345/todos/456.json", response_body: full_todo)

    todo = @account.todos.edit(todo_id: 456) { |t| t.content }

    assert_equal "Test todo", todo["content"]
    assert_not_requested :put, "https://3.basecampapi.com/12345/todos/456.json"
  end

  def test_edit_sends_notify_only_when_true
    stub_get("/12345/todos/456.json", response_body: full_todo)

    @account.todos.edit(todo_id: 456) { |t| t.notify = false }

    assert_not_requested :put, "https://3.basecampapi.com/12345/todos/456.json"

    captured = capture_put
    @account.todos.edit(todo_id: 456) do |t|
      t.assignee_ids = [ 7 ]
      t.notify = true
    end
    assert_equal({ "assignee_ids" => [ 7 ], "notify" => true }, put_body(captured))
  end

  # A directive never decides that an edit writes: notify alone, true or
  # false, sends no PUT and returns the read.
  [ true, false ].each do |notify|
    define_method("test_edit_assigning_only_notify_#{notify}_sends_no_put") do
      stub_get("/12345/todos/456.json", response_body: full_todo)

      todo = @account.todos.edit(todo_id: 456) { |t| t.notify = notify }

      assert_equal "Test todo", todo["content"]
      assert_not_requested :put, "https://3.basecampapi.com/12345/todos/456.json"
    end
  end

  # Nor beside a stored field assigned nothing to send: a nil schedule isn't
  # sent, so notify has nothing to ride along with.
  def test_edit_notify_beside_a_nil_schedule_sends_no_put
    stub_get("/12345/todos/456.json", response_body: full_todo)

    @account.todos.edit(todo_id: 456) do |t|
      t.repetition_schedule_attributes = nil
      t.notify = true
    end

    assert_not_requested :put, "https://3.basecampapi.com/12345/todos/456.json"
  end

  # A field changed in place is sent, like one assigned; what the block
  # left alone is not.
  def test_edit_sends_fields_changed_in_place
    captured = stub_todo_get_and_put(todo: full_todo)
    seeded = nil

    @account.todos.edit(todo_id: 456) do |t|
      seeded = t.assignee_ids.dup
      t.assignee_ids << 5
      t.content << "!"
    end

    assert_equal({ "content" => "#{full_todo["content"]}!", "assignee_ids" => seeded + [ 5 ] }, put_body(captured))
  end

  def test_edit_sends_nothing_for_an_in_place_change_undone
    stub_get("/12345/todos/456.json", response_body: full_todo)

    @account.todos.edit(todo_id: 456) do |t|
      t.assignee_ids << 5
      t.assignee_ids.pop
    end

    assert_not_requested :put, "https://3.basecampapi.com/12345/todos/456.json"
  end

  def test_edit_repetition_schedule_is_write_only
    captured = stub_todo_get_and_put(todo: repeating_todo)

    @account.todos.edit(todo_id: 456) do |t|
      assert_nil t.repetition_schedule_attributes
      t.content = "Water the plants"
    end

    body = put_body(captured)
    assert_equal({ "content" => "Water the plants" }, body)
  end

  def test_edit_sends_a_repetition_schedule_when_set
    captured = stub_todo_get_and_put(todo: repeating_todo)

    @account.todos.edit(todo_id: 456) do |t|
      t.repetition_schedule_attributes = { "schedule" => { "frequency" => "" } }
    end

    assert_equal({ "repetition_schedule_attributes" => { "schedule" => { "frequency" => "" } } }, put_body(captured))
  end

  def test_edit_block_error_aborts_without_put
    stub_get("/12345/todos/456.json", response_body: full_todo)

    assert_raises(RuntimeError) do
      @account.todos.edit(todo_id: 456) do |t|
        t.content = "never sent"
        raise "boom"
      end
    end

    assert_not_requested :put, "https://3.basecampapi.com/12345/todos/456.json"
  end

  def test_edit_requires_a_block
    assert_raises(ArgumentError) { @account.todos.edit(todo_id: 456) }
  end

  def test_edit_nil_id_list_raises_usage_error_without_put
    stub_get("/12345/todos/456.json", response_body: full_todo)

    assert_raises(Basecamp::UsageError) do
      @account.todos.edit(todo_id: 456) { |t| t.assignee_ids = nil }
    end

    assert_not_requested :put, "https://3.basecampapi.com/12345/todos/456.json"
  end

  def test_edit_refuses_a_read_that_is_not_an_object
    stub_get("/12345/todos/456.json", response_body: [])
    captured = capture_put
    ran = false

    error = assert_raises(Basecamp::ApiError) { @account.todos.edit(todo_id: 456) { |_t| ran = true } }

    assert_not error.retryable
    assert_not ran, "the block ran on a read it can't see"
    assert_empty captured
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

  def test_get_todo_decodes_repetition_schedule
    stub_get("/12345/todos/456.json", response_body: repeating_todo)

    todo = @account.todos.get(todo_id: 456)

    assert_equal "every_week", todo.dig("repetition_schedule", "frequency")
    typed = Basecamp::Types::Todo.new(todo)
    assert_kind_of Basecamp::Types::RecurrenceSchedule, typed.repetition_schedule
    assert_equal "every_week", typed.repetition_schedule.frequency
    assert_equal [ 4 ], typed.repetition_schedule.days
  end

  # --- replace: the whole writable state, by explicit clears ----------------
  #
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
