# frozen_string_literal: true

# Tests for the TodolistsService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - Uses :id instead of :todolist_id for single-resource operations
# - Single-resource paths carry .json

require "test_helper"

class TodolistsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  # The canonical fixture with a non-empty description, so "preserved" and
  # "cleared" are distinguishable in the PUT body.
  def full_todolist
    load_fixture("todolists/get.json").merge(
      "id" => 2,
      "name" => "Hardware",
      "description" => "<p>Ship the hardware</p>"
    )
  end

  # A todolist GROUP as BC3 renders it on the same route, taken from the shared
  # fixture rather than hand-rolled: todolists/groups/{index,show}.json.jbuilder
  # render todolists/_todolist.json.jbuilder, so a group IS a Todolist and
  # since #544 it is the same modelled shape — description included. What
  # differs is structural, never the type string: the parent is a Todolist, so
  # group_position_url stands in for groups_url. Renumbered onto id 2 so it
  # answers the same stubbed route as full_todolist.
  def group_shaped_todolist
    load_fixture("todolist_groups/get.json").merge("id" => 2, "name" => "Peripherals")
  end

  # Captures every PUT body so a test can assert the exact request count and
  # the exact bytes, not just "a PUT happened".
  def capture_put(response)
    captured = { bodies: [] }
    stub_request(:put, "#{BASE_URL}/12345/todolists/2.json")
      .with { |req| captured[:bodies] << JSON.parse(req.body) }
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })
    captured
  end

  def stub_todolist_get_and_put(todolist: full_todolist)
    stub_get("/12345/todolists/2.json", response_body: todolist)
    capture_put(todolist)
  end

  def test_list
    # color and comments_app_url are @required on Todolist (#630) —
    # _todolist.json.jbuilder emits color in both branches of its
    # todolist_group? conditional and comments_app_url from a route helper — so
    # they belong in even a minimal stub, like description_attachments already
    # does. Ruby does not strictly decode, so their absence would go unnoticed
    # while leaving a payload BC3 cannot produce in the suite.
    response = [ { "id" => 1, "name" => "Sprint Tasks", "completed_ratio" => "3/10", "description_attachments" => [],
                   "color" => "blue", "comments_app_url" => "https://3.basecamp.com/12345/buckets/1/recordings/1/comments" } ]

    stub_request(:get, %r{https://3\.basecampapi\.com/12345/todosets/\d+/todolists\.json})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todolists.list(todoset_id: 2).to_a
    assert_kind_of Array, result
    assert_equal "Sprint Tasks", result.first["name"]
  end

  def test_list_with_status
    response = [ { "id" => 1, "name" => "Archived List", "status" => "archived", "description_attachments" => [],
                   "color" => "blue", "comments_app_url" => "https://3.basecamp.com/12345/buckets/1/recordings/1/comments" } ]

    stub_request(:get, %r{https://3\.basecampapi\.com/12345/todosets/\d+/todolists\.json\?status=archived})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todolists.list(todoset_id: 2, status: "archived").to_a
    assert_equal "archived", result.first["status"]
  end

  # Uses the canonical fixture rather than a hand-rolled hash: Todolist has a
  # dozen required members (bubble_up_url among them) and a minimal stub is a
  # payload BC3 cannot produce. spec/fixtures is validated by
  # `make check-fixture-coverage`, so this stub cannot drift from the contract.
  def test_get
    response = load_fixture("todolists/get.json")

    # Generated service uses /todolists/{id}.json
    stub_request(:get, %r{https://3\.basecampapi\.com/12345/todolists/\d+\.json$})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todolists.get(id: 2)
    assert_equal response["name"], result["name"]
    # bubble_up_url is @required on Todolist: todolists/_todolist.json.jbuilder
    # renders the shared recording partial with bubbleupable: true
    # unconditionally, so every projection of this shape carries it.
    assert result.key?("bubble_up_url"), "required bubble_up_url must be present"
  end

  def test_get_expanded_sends_the_param_and_reads_the_nested_members
    response = load_fixture("todolists/get-expanded.json")
    stub_request(:get, "https://3.basecampapi.com/12345/todolists/1069479519.json?expanded=true")
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todolists.get(id: 1069479519, expanded: true)

    assert_equal "Parts and wiring for the locator.", result["plain_text_description"]
    assert_equal [ 1069479520 ], result["remaining_todos"].map { |t| t["id"] }
    assert_equal [ 1069479525 ], result["recently_completed_todos"].map { |t| t["id"] }
    group = result["groups"].first
    assert_equal 1069479600, group["id"]
    assert_equal [ 1069479601 ], group["remaining_todos"].map { |t| t["id"] }
  end

  # A group's people are FlexibleInt64 sites too: an id out of int64 range
  # fails the read there, as it does at the list's own creator.
  def test_get_expanded_reads_a_person_id_inside_a_group_as_go_does
    [ ->(g) { g["creator"] }, ->(g) { g["remaining_todos"][0]["creator"] } ].each do |person|
      response = load_fixture("todolists/get-expanded.json")
      person.call(response["groups"][0])["id"] = "9223372036854775808"
      stub_request(:get, "https://3.basecampapi.com/12345/todolists/1069479519.json?expanded=true")
        .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

      error = assert_raises(Basecamp::ApiError) { @account.todolists.get(id: 1069479519, expanded: true) }
      assert_match(/GetTodolistOrGroup.*groups/, error.message)
    end
  end

  def test_get_sends_no_expanded_param_by_default
    stub_request(:get, "https://3.basecampapi.com/12345/todolists/2.json")
      .to_return(status: 200, body: load_fixture("todolists/get.json").to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todolists.get(id: 2)

    assert_not result.key?("remaining_todos")
    assert_requested(:get, "https://3.basecampapi.com/12345/todolists/2.json")
  end

  def test_get_expanded_raises_not_found
    stub_request(:get, "https://3.basecampapi.com/12345/todolists/999.json?expanded=true")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) do
      @account.todolists.get(id: 999, expanded: true)
    end
  end

  def test_create
    response = { "id" => 1, "name" => "New List", "description_attachments" => [],
                 "color" => "blue", "comments_app_url" => "https://3.basecamp.com/12345/buckets/1/recordings/1/comments" }

    stub_request(:post, %r{https://3\.basecampapi\.com/12345/todosets/\d+/todolists\.json})
      .to_return(status: 201, body: response.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.todolists.create(todoset_id: 2, name: "New List")
    assert_equal "New List", result["name"]
  end

  # ---------------------------------------------------------------------
  # replace: writes the whole writable state. Basecamp keeps what a body
  # omits, so replace sends an unset description as "" (explicit clears).
  # ---------------------------------------------------------------------

  def test_replace_sends_exactly_one_put
    response = { "id" => 2, "name" => "Updated List", "description" => "", "description_attachments" => [],
                 "color" => "blue", "comments_app_url" => "https://3.basecamp.com/12345/buckets/1/recordings/2/comments" }
    captured = capture_put(response)

    result = @account.todolists.replace(id: 2, name: "Updated List")

    assert_equal "Updated List", result["name"]
    # One request, no read-before-write.
    assert_requested :put, "#{BASE_URL}/12345/todolists/2.json", times: 1
    assert_not_requested :get, "#{BASE_URL}/12345/todolists/2.json"
    assert_equal 1, captured[:bodies].length
    # The unset description goes out as "" (explicitClears), so the clear
    # holds whether or not the server clears what a body omits.
    assert_equal({ "name" => "Updated List", "description" => "" }, captured[:bodies].first)
  end

  def test_replace_sends_an_explicit_empty_description
    response = { "id" => 2, "name" => "Updated List", "description" => "", "description_attachments" => [],
                 "color" => "blue", "comments_app_url" => "https://3.basecamp.com/12345/buckets/1/recordings/2/comments" }
    captured = capture_put(response)

    @account.todolists.replace(id: 2, name: "Updated List", description: "")

    # "" survives compact_params (which strips only nil), so a caller who
    # states the clear gets a present-and-empty key, never JSON null.
    assert_equal({ "name" => "Updated List", "description" => "" }, captured[:bodies].first)
  end

  # ---------------------------------------------------------------------
  # update / edit. Basecamp keeps every field a todolist update leaves out
  # (bc3#15113): update is one PUT of the fields set; edit is a GET and a
  # PUT of the fields its block assigned.
  # ---------------------------------------------------------------------

  def test_update_is_one_put_of_the_set_fields_alone
    captured = capture_put(full_todolist)

    result = @account.todolists.update(id: 2, name: "Renamed")

    assert_equal 2, result["id"]
    assert_equal [ { "name" => "Renamed" } ], captured[:bodies]
    assert_not_requested :get, "#{BASE_URL}/12345/todolists/2.json"
  end

  def test_update_sends_an_explicit_empty_description
    captured = capture_put(full_todolist)

    @account.todolists.update(id: 2, description: "")

    assert_equal [ { "description" => "" } ], captured[:bodies]
  end

  def test_update_sends_a_blank_name_as_given
    captured = capture_put(full_todolist)

    @account.todolists.update(id: 2, name: "")

    # Basecamp refuses a blank name with 422; the SDK sends what was set.
    assert_equal [ { "name" => "" } ], captured[:bodies]
  end

  def test_update_with_nothing_set_sends_an_empty_body
    captured = capture_put(full_todolist)

    @account.todolists.update(id: 2)

    assert_equal [ {} ], captured[:bodies]
  end

  def test_update_of_a_group_takes_the_same_path
    captured = capture_put(group_shaped_todolist)

    @account.todolists.update(id: 2, description: "<p>Revised</p>")

    assert_equal [ { "description" => "<p>Revised</p>" } ], captured[:bodies]
  end

  def test_update_hooks_observe_the_replace_alone
    events = []
    account = create_account_client(account_id: "12345", hooks: CapturingHooks.new(events))
    capture_put(full_todolist)

    account.todolists.update(id: 2, name: "observed")

    assert_equal [ %w[todolists replace] ], events.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  def test_edit_sends_only_the_assigned_fields
    captured = stub_todolist_get_and_put

    @account.todolists.edit(id: 2) do |list|
      assert_equal "Hardware", list.name
      assert_equal "<p>Ship the hardware</p>", list.description
      list.description = ""
    end

    assert_equal [ { "description" => "" } ], captured[:bodies]
  end

  def test_edit_sends_an_assignment_of_the_value_already_held
    captured = stub_todolist_get_and_put

    @account.todolists.edit(id: 2) { |list| list.name = list.name }

    assert_equal [ { "name" => "Hardware" } ], captured[:bodies]
  end

  def test_edit_nil_description_clears_present_and_empty
    captured = stub_todolist_get_and_put

    @account.todolists.edit(id: 2) { |list| list.description = nil }

    assert_equal [ { "description" => "" } ], captured[:bodies]
  end

  def test_edit_that_assigns_nothing_sends_no_put_and_returns_the_read
    captured = stub_todolist_get_and_put

    result = @account.todolists.edit(id: 2) { |list| list.name }

    assert_equal "Hardware", result["name"]
    assert_empty captured[:bodies]
  end

  def test_edit_block_error_aborts_without_put
    captured = stub_todolist_get_and_put

    assert_raises(RuntimeError) do
      @account.todolists.edit(id: 2) do |list|
        list.name = "never sent"
        raise "boom"
      end
    end

    assert_empty captured[:bodies]
  end

  def test_edit_requires_a_block
    assert_raises(ArgumentError) { @account.todolists.edit(id: 2) }
  end

  # The one place edit sends a field the block didn't assign: Basecamp
  # refuses a body of track_todolist alone, so the name as read goes beside it.
  [ true, false ].each do |track|
    define_method("test_edit_assigning_only_track_todolist_#{track}_sends_the_read_name_beside_it") do
      captured = stub_todolist_get_and_put

      @account.todolists.edit(id: 2) { |list| list.track_todolist = track }

      assert_equal [ { "name" => "Hardware", "track_todolist" => track } ], captured[:bodies]
    end
  end

  def test_edit_assigning_only_a_nil_track_todolist_sends_no_put
    captured = stub_todolist_get_and_put

    @account.todolists.edit(id: 2) { |list| list.track_todolist = nil }

    assert_empty captured[:bodies]
  end

  def test_edit_sends_a_field_changed_in_place
    captured = stub_todolist_get_and_put
    seeded = nil

    @account.todolists.edit(id: 2) do |list|
      seeded = list.name.dup
      list.name << "!"
    end

    assert_equal [ { "name" => "#{seeded}!" } ], captured[:bodies]
  end

  def test_edit_hooks_observe_get_then_replace
    events = []
    account = create_account_client(account_id: "12345", hooks: CapturingHooks.new(events))
    stub_todolist_get_and_put

    account.todolists.edit(id: 2) { |list| list.name = "observed" }

    assert_equal [ %w[todolists get], %w[todolists replace] ], \
                 events.map { |e| [ e[:info].service, e[:info].operation ] }
  end

  def test_reposition
    captured = {}
    stub_request(:put, "https://3.basecampapi.com/12345/todosets/todolists/2/position.json")
      .with { |req| captured[:body] = JSON.parse(req.body) }
      .to_return(status: 204)

    assert_nil @account.todolists.reposition(todolist_id: 2, position: 3)
    assert_equal({ "position" => 3 }, captured[:body])
  end

  def test_reposition_sends_show_completed_and_parent_id
    url = "#{BASE_URL}/12345/todosets/todolists/2/position.json"
    stub_request(:put, url).to_return(status: 204)

    @account.todolists.reposition(todolist_id: 2, position: 1, show_completed: true, parent_id: 7)

    assert_requested(:put, url, body: { "position" => 1, "show_completed" => true, "parent_id" => 7 }, times: 1)
  end

  # Write-only: no response says whether a list is tracked, so an unset one must
  # Write-only: no response says whether a list is tracked, so an unset one must
  # stay off the wire, and an explicit false must not.
  { nil => {}, true => { "track_todolist" => true }, false => { "track_todolist" => false } }.each do |track, sent|
    define_method("test_track_todolist_#{track.inspect}_is_sent_only_when_set") do
      captured = stub_todolist_get_and_put
      stub_request(:post, "#{BASE_URL}/12345/todosets/3/todolists.json")
        .to_return(status: 201, body: full_todolist.to_json, headers: { "Content-Type" => "application/json" })

      @account.todolists.update(id: 2, name: "Hardware", track_todolist: track)
      @account.todolists.edit(id: 2) do |list|
        assert_nil list.track_todolist
        list.name = "Hardware"
        list.track_todolist = track
      end
      @account.todolists.replace(id: 2, name: "Hardware", track_todolist: track)
      @account.todolists.create(todoset_id: 3, name: "Hardware", track_todolist: track)

      named = { "name" => "Hardware" }.merge(sent)
      replaced = { "name" => "Hardware", "description" => "" }.merge(sent)
      assert_equal [ named, named, replaced ], captured[:bodies]
      assert_requested(:post, "#{BASE_URL}/12345/todosets/3/todolists.json", body: { "name" => "Hardware" }.merge(sent), times: 1)
    end
  end

  def test_reposition_not_found
    stub_request(:put, "https://3.basecampapi.com/12345/todosets/todolists/999/position.json")
      .to_return(status: 404, body: "")

    assert_raises(Basecamp::NotFoundError) do
      @account.todolists.reposition(todolist_id: 999, position: 1)
    end
  end

  # The get/update path label is the unsuffixed `{id}`. resource_id must still
  # carry it (predicate is `end_with?("Id") || == "id"`); a suffix-only
  # regression would silently drop resource_id here.
  def test_get_operation_metadata
    events = []
    account = create_account_client(account_id: "12345", hooks: CapturingHooks.new(events))

    response = { "id" => 2, "name" => "Sprint Tasks", "description_attachments" => [],
                 "color" => "blue", "comments_app_url" => "https://3.basecamp.com/12345/buckets/1/recordings/2/comments" }
    stub_request(:get, %r{https://3\.basecampapi\.com/12345/todolists/\d+\.json$})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    account.todolists.get(id: 2)

    event = events.find { |e| e[:event] == :on_operation_start }
    assert event, "Expected on_operation_start to fire"
    info = event[:info]
    assert_equal "todolists", info.service
    assert_equal "get", info.operation
    assert_equal 2, info.resource_id
  end

  # The wire operation is `replace`, not `update`: `update` is the composite
  # in TodolistsExtensions and emits no operation of its own.
  def test_replace_operation_metadata
    events = []
    account = create_account_client(account_id: "12345", hooks: CapturingHooks.new(events))

    response = { "id" => 2, "name" => "Updated List", "description_attachments" => [],
                 "color" => "blue", "comments_app_url" => "https://3.basecamp.com/12345/buckets/1/recordings/2/comments" }
    stub_request(:put, %r{https://3\.basecampapi\.com/12345/todolists/\d+\.json$})
      .to_return(status: 200, body: response.to_json, headers: { "Content-Type" => "application/json" })

    account.todolists.replace(id: 2, name: "Updated List")

    event = events.find { |e| e[:event] == :on_operation_start }
    assert event, "Expected on_operation_start to fire"
    info = event[:info]
    assert_equal "todolists", info.service
    assert_equal "replace", info.operation
    assert_equal 2, info.resource_id
  end

  private

  # Captures the OperationInfo passed to on_operation_start so tests can
  # assert the metadata emitted by the real generated service call.
  class CapturingHooks
    include Basecamp::Hooks

    def initialize(events)
      @events = events
    end

    def on_operation_start(info)
      @events << { event: :on_operation_start, info: info }
    end
  end
end
