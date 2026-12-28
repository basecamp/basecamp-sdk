# frozen_string_literal: true

require "test_helper"

class MyAssignmentsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_get_my_assignments_decodes_assignees
    # bc3's people/_person_minimal partial renders id, name and avatar_url
    # unconditionally, so an assignee always carries all three keys (#659).
    stub_get("/12345/my/assignments.json", response_body: {
      "priorities" => [
        { "id" => 1, "app_url" => "https://3.basecamp.com/12345/buckets/2/todos/1", "content" => "Priority task",
          "starts_on" => nil, "due_on" => nil,
          "bucket" => { "id" => 2, "name" => "The Leto Laptop", "app_url" => "https://3.basecamp.com/12345/projects/2" },
          "completed" => false, "type" => "todo", "comments_count" => 0, "has_description" => false,
          "parent" => { "id" => 3, "title" => "Launch", "app_url" => "https://3.basecamp.com/12345/buckets/2/todolists/3" },
          "children" => [],
          "assignees" => [ { "id" => 1049715914, "name" => "Victor Cooper",
                             "avatar_url" => "https://example.com/avatar" } ] }
      ],
      "non_priorities" => []
    })

    result = @account.my_assignments.get_my_assignments

    assignee = result["priorities"][0]["assignees"][0]
    assert_equal 1049715914, assignee["id"]
    assert_equal "Victor Cooper", assignee["name"]
    assert_equal "https://example.com/avatar", assignee["avatar_url"]
  end

  def test_prioritize_assignment_posts_the_recording_id
    stub_request(:post, "https://3.basecampapi.com/12345/my/priorities.json")
      .with(body: { "id" => 1069479801 }.to_json)
      .to_return(status: 204, body: "")

    @account.my_assignments.prioritize_assignment(id: 1069479801)

    assert_requested(:post, "https://3.basecampapi.com/12345/my/priorities.json")
  end

  def test_prioritize_assignment_raises_not_found
    stub_request(:post, "https://3.basecampapi.com/12345/my/priorities.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) do
      @account.my_assignments.prioritize_assignment(id: 999)
    end
  end

  def test_deprioritize_assignment_deletes_the_exact_recording
    stub_request(:delete, "https://3.basecampapi.com/12345/my/priorities/1069479801.json")
      .to_return(status: 204, body: "")

    @account.my_assignments.deprioritize_assignment(recording_id: 1069479801)

    assert_requested(:delete, "https://3.basecampapi.com/12345/my/priorities/1069479801.json")
  end

  def test_deprioritize_assignment_raises_forbidden
    stub_request(:delete, "https://3.basecampapi.com/12345/my/priorities/1069479801.json")
      .to_return(status: 403, body: { "error" => "Forbidden" }.to_json,
                 headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::ForbiddenError) do
      @account.my_assignments.deprioritize_assignment(recording_id: 1069479801)
    end
  end

  def test_reorder_up_next_posts_source_and_position
    stub_request(:post, "https://3.basecampapi.com/12345/my/priority_moves.json")
      .with(body: { "source_id" => 1069479801, "position" => 1 }.to_json)
      .to_return(status: 204, body: "")

    @account.my_assignments.reorder_up_next(source_id: 1069479801, position: 1)

    assert_requested(:post, "https://3.basecampapi.com/12345/my/priority_moves.json")
  end

  def test_reorder_up_next_raises_on_typed_400
    stub_request(:post, "https://3.basecampapi.com/12345/my/priority_moves.json")
      .to_return(status: 400, body: { "error" => "Position must be an integer." }.to_json,
                 headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::Error) do
      @account.my_assignments.reorder_up_next(source_id: 1069479801, position: 2)
    end
  end

  def test_reorder_up_next_raises_validation_error_on_typed_422
    stub_request(:post, "https://3.basecampapi.com/12345/my/priority_moves.json")
      .to_return(status: 422, body: { "error" => "Position must be between 1 and 3." }.to_json,
                 headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::ValidationError) do
      @account.my_assignments.reorder_up_next(source_id: 1069479801, position: 99)
    end
  end

  def test_reorder_up_next_raises_not_found_on_bare_404
    stub_request(:post, "https://3.basecampapi.com/12345/my/priority_moves.json")
      .to_return(status: 404, body: "")

    assert_raises(Basecamp::NotFoundError) do
      @account.my_assignments.reorder_up_next(source_id: 999, position: 1)
    end
  end

  # A cursor with the escaped characters a decode and a rebuild would change.
  CURSOR = "eyJwYWdlIjoyfQ%2B%2F%3D%3D"
  DECODED_CURSOR = "eyJwYWdlIjoyfQ+/=="

  def test_by_project_lists_follow_the_cursor_and_keep_a_project_that_repeats
    {
      list_my_assignments_by_project: "/12345/my/assignments/buckets.json",
      list_my_assignings_by_project: "/12345/my/assignings/buckets.json"
    }.each do |method, path|
      queries = stub_two_pages(path, CURSOR, load_fixture("my_assignments/by_project.json"),
        load_fixture("my_assignments/by_project_next_page.json"))

      projects = @account.my_assignments.public_send(method).to_a

      assert_equal [ nil, "page=#{DECODED_CURSOR}" ], queries
      assert_equal [ 2085958504, 2085958503, 2085958503 ], projects.map { |project| project["id"] }
      assert_equal true, projects[0]["starred"]
      assert_equal "Todolist", projects[0]["lists"][0]["type"]
      assert_equal "Marketing Campaign: TV Ad", projects[0]["lists"][0]["title"]
      assert_equal "Lisa Larue", projects[2]["lists"][0]["assignments"][0]["content"]
    end
  end

  def test_by_project_page_reads_one_page_and_follows_its_continuation
    queries = stub_two_pages("/12345/my/assignments/buckets.json", CURSOR,
      load_fixture("my_assignments/by_project.json"), load_fixture("my_assignments/by_project_next_page.json"))

    first = @account.my_assignments.list_my_assignments_by_project_page
    last = @account.my_assignments.list_my_assignments_by_project_page(continuation: first.next)

    assert_equal 2, first.items.length
    assert_equal [ 2085958503 ], last.items.map { |project| project["id"] }
    assert_nil last.next
    assert_equal [ nil, "page=#{DECODED_CURSOR}" ], queries
  end

  def test_list_my_overdue_assignings_follows_the_cursor
    queries = stub_two_pages("/12345/my/assignings/overdue.json", CURSOR,
      load_fixture("my_assignments/overdue_assignings.json"), [ { "id" => 2 } ])

    overdue = @account.my_assignments.list_my_overdue_assignings.to_a

    assert_equal [ 1069479801, 2 ], overdue.map { |assignment| assignment["id"] }
    assert_equal "2026-05-25", overdue[0]["due_on"]
    assert_equal [ nil, "page=#{DECODED_CURSOR}" ], queries
  end

  def test_list_my_completed_assignings_sends_no_page_unless_asked
    queries = stub_two_pages("/12345/my/assignings/completed.json", "2", [ { "id" => 1 } ], [ { "id" => 2 } ])

    assert_equal 2, @account.my_assignments.list_my_completed_assignings.to_a.length
    assert_equal [ 2 ], @account.my_assignments.list_my_completed_assignings(page: 2).map { |assignment| assignment["id"] }
    assert_equal [ nil, "page=2", "page=2" ], queries
  end

  # Without a page Basecamp answers the whole list; page=1 is what makes it page.
  def test_list_my_completed_assignments_asks_for_page_one
    queries = stub_two_pages("/12345/my/assignments/completed.json", "2", [ { "id" => 1 } ], [ { "id" => 2 } ])

    @account.my_assignments.get_my_completed_assignments
    assert_equal 2, @account.my_assignments.list_my_completed_assignments.to_a.length
    first = @account.my_assignments.list_my_completed_assignments_page
    @account.my_assignments.list_my_completed_assignments_page(continuation: first.next)

    assert_equal [ nil, "page=1", "page=2", "page=1", "page=2" ], queries
  end

  # The by-project and assigned-to-others routes answer 404 where Basecamp doesn't serve them yet.
  def test_each_list_raises_not_found
    {
      list_my_assignments_by_project: "assignments/buckets.json",
      list_my_assignings_by_project: "assignings/buckets.json",
      list_my_overdue_assignings: "assignings/overdue.json",
      list_my_completed_assignings: "assignings/completed.json",
      list_my_completed_assignments: "assignments/completed.json?page=1"
    }.each do |method, path|
      stub_request(:get, "https://3.basecampapi.com/12345/my/#{path}").to_return(status: 404, body: "")

      assert_raises(Basecamp::NotFoundError, method.to_s) { @account.my_assignments.public_send(method).to_a }
    end
  end

  private
    # Answers path's first request with first and a next link, and that link
    # with second. Returns the queries sent, decoded, in order.
    def stub_two_pages(path, page, first, second)
      [].tap do |queries|
        url = "https://3.basecampapi.com#{path}"
        stub_request(:get, /\A#{Regexp.escape(url)}/).to_return do |request|
          # WebMock unescapes some of a query, so compare it decoded.
          query = request.uri.query&.then { |sent| URI.decode_www_form_component(sent) }
          queries << query
          headers = { "Content-Type" => "application/json" }
          if query == "page=#{URI.decode_www_form_component(page)}"
            { status: 200, body: second.to_json, headers: headers }
          else
            { status: 200, body: first.to_json, headers: headers.merge("Link" => %(<#{url}?page=#{page}>; rel="next")) }
          end
        end
      end
    end
end
