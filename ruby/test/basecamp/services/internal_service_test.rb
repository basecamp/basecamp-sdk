# frozen_string_literal: true

# Tests for the InternalService (generated from OpenAPI spec)
#
# Internal operations serve first-party clients (Basecamp's own apps and CLI):
# BC3 answers a personal access token or third-party OAuth client with a 404, so that is the error case each one is tested against.

require "test_helper"

class InternalServiceTest < Minitest::Test
  include TestHelper

  AUTHOR = {
    "id" => 1049715916,
    "name" => "Cheryl Walters",
    "avatar_url" => "https://3.basecamp-static.com/195539477/people/1049715916/avatar"
  }.freeze

  def setup
    @account = create_account_client(account_id: "12345")
  end

  # A navigation entry is the GetPing projection plus reading state (unreads)
  # or the latest line's excerpt (recents).
  def unread
    load_fixture("pings/get.json").merge(
      "unread_count" => 3,
      "unread_at" => "2022-11-22T09:12:44.118Z",
      "read_at" => "2022-11-22T08:00:00.000Z",
      "unread_url" => "https://3.basecamp.com/195539477/buckets/2085958600/chats/1069479600@1069479700",
      "text_excerpt" => "Shipping Friday?",
      "text_excerpt_author" => AUTHOR
    )
  end

  def recent
    load_fixture("pings/get.json").merge(
      "id" => 2085958601,
      "title" => "Annie Bryan",
      "named" => false,
      "text_excerpt" => "Thanks!",
      "text_excerpt_author" => AUTHOR
    )
  end

  def assignment(id, content)
    {
      "id" => id,
      "app_url" => "https://3.basecamp.com/12345/buckets/2085958499/todos/#{id}",
      "content" => content,
      "due_on" => "2026-12-04",
      "completed" => false,
      "type" => "todo",
      "bucket" => { "id" => 2085958499, "name" => "The Leto Laptop" },
      "assignees" => [ { "id" => 1049715914, "name" => "Victor Cooper", "avatar_url" => "https://example.com/avatar" } ]
    }
  end

  def test_accessor
    assert_kind_of Basecamp::Services::InternalService, @account.internal
  end

  def test_get_navigation_pings
    stub_request(:get, "#{BASE_URL}/12345/my/navigation/pings.json")
      .with(query: { "limit" => "5" })
      .to_return(status: 200, body: { "unreads" => [ unread ], "recents" => [ recent ] }.to_json,
                 headers: { "Content-Type" => "application/json" })

    result = @account.internal.get_navigation_pings(limit: 5)

    u = result["unreads"].first
    assert_equal 2085958600, u["id"]
    assert_equal 3, u["unread_count"]
    assert_equal "Cheryl Walters", u.dig("text_excerpt_author", "name")
    assert_equal false, result["recents"].first["named"]
    assert_equal "Thanks!", result["recents"].first["text_excerpt"]
  end

  # recents is absent, not empty, when the user has no active Pings.
  def test_get_navigation_pings_without_recents
    stub_get("/12345/my/navigation/pings.json", response_body: { "unreads" => [] })

    result = @account.internal.get_navigation_pings

    assert_equal [], result["unreads"]
    assert_not result.key?("recents")
  end

  def test_get_navigation_pings_not_found
    stub_get("/12345/my/navigation/pings.json", status: 404, response_body: { "error" => "Not found" })

    assert_raises(Basecamp::NotFoundError) { @account.internal.get_navigation_pings }
  end

  def test_get_navigation_assignments
    stub_get("/12345/my/navigation/assignment.json", response_body: {
      "priorities" => [ assignment(1069479801, "Ship the hardware") ],
      "non_priorities" => [ assignment(1069479802, "Write the launch post") ]
    })

    result = @account.internal.get_navigation_assignments

    assert_equal "Ship the hardware", result["priorities"].first["content"]
    assert_equal "Victor Cooper", result["priorities"].first["assignees"].first["name"]
    assert_equal 1069479802, result["non_priorities"].first["id"]
  end

  def test_get_navigation_assignments_not_found
    stub_get("/12345/my/navigation/assignment.json", status: 404, response_body: { "error" => "Not found" })

    assert_raises(Basecamp::NotFoundError) { @account.internal.get_navigation_assignments }
  end
end
