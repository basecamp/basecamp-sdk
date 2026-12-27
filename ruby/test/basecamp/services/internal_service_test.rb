# frozen_string_literal: true

# Tests for the InternalService (generated from OpenAPI spec)
#
# Internal operations serve first-party clients (Basecamp's own apps and CLI):
# BC3 answers a personal access token or third-party OAuth client with a 404
# (401 for the device operations), so that is the error case each is tested against.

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
      "unread_url" => "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--a1b2.json",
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
  # Device registration (Internal::DevicesController). Unlike the navigation
  # reads, bc3 refuses a client it does not trust with 401, not 404.
  DEVICE = {
    "id" => 1069479901,
    "user_id" => 1049715920,
    "name" => "Annie's iPhone",
    "platform" => "ios",
    "token" => "apns-device-token",
    "uuid" => "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
    "created_at" => "2026-11-30T09:00:00.000Z",
    "updated_at" => "2026-12-01T14:05:00.000Z"
  }.freeze

  def test_create_device_posts_a_flat_body
    stub_request(:post, "#{BASE_URL}/12345/internal/devices.json")
      .with(body: { "name" => "Annie's iPhone", "token" => DEVICE["token"], "platform" => "ios", "uuid" => DEVICE["uuid"] })
      .to_return(status: 200, body: DEVICE.to_json, headers: { "Content-Type" => "application/json" })

    result = @account.internal.create_device(name: "Annie's iPhone", token: DEVICE["token"], platform: "ios", uuid: DEVICE["uuid"])

    assert_equal 1069479901, result["id"]
    assert_equal 1049715920, result["user_id"]
    assert_equal DEVICE["uuid"], result["uuid"]
  end

  def test_create_device_unauthorized_for_an_untrusted_client
    stub_request(:post, "#{BASE_URL}/12345/internal/devices.json").to_return(status: 401, body: "")

    assert_raises(Basecamp::AuthError) do
      @account.internal.create_device(name: "Annie's iPhone", token: DEVICE["token"], platform: "ios", uuid: DEVICE["uuid"])
    end
  end

  def test_get_device
    stub_get("/12345/internal/devices/1069479901.json", response_body: DEVICE.merge("platform" => nil, "uuid" => nil))

    result = @account.internal.get_device(device_id: 1069479901)

    assert_equal "Annie's iPhone", result["name"]
    assert_nil result["platform"]
  end

  def test_get_device_not_found
    stub_get("/12345/internal/devices/1069479901.json", status: 404, response_body: { "error" => "Not found" })

    assert_raises(Basecamp::NotFoundError) { @account.internal.get_device(device_id: 1069479901) }
  end

  def test_update_device_puts_only_the_members_given
    stub_request(:put, "#{BASE_URL}/12345/internal/devices/1069479901.json")
      .with(body: { "token" => "fresh-token" })
      .to_return(status: 204, body: "")

    assert_nil @account.internal.update_device(device_id: 1069479901, token: "fresh-token")
  end

  def test_update_device_validation
    stub_request(:put, "#{BASE_URL}/12345/internal/devices/1069479901.json")
      .to_return(status: 422, body: { "platform" => [ "is not included in the list" ] }.to_json,
                 headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::ValidationError) { @account.internal.update_device(device_id: 1069479901, platform: "windows") }
  end

  def test_delete_device
    stub_delete("/12345/internal/devices/1069479901.json")

    assert_nil @account.internal.delete_device(device_id: 1069479901)
    assert_requested :delete, "#{BASE_URL}/12345/internal/devices/1069479901.json", times: 1
  end

  def test_delete_device_not_found
    stub_request(:delete, "#{BASE_URL}/12345/internal/devices/1069479901.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) { @account.internal.delete_device(device_id: 1069479901) }
  end

  def test_create_reply_posts_the_content
    stub = stub_request(:post, "#{BASE_URL}/12345/internal/replies/1069479400.json")
      .with(body: { "content" => "On my way" })
      .to_return(status: 204, body: "")

    assert_nil @account.internal.create_reply(recording_id: 1069479400, content: "On my way")
    assert_requested stub, times: 1
  end

  def test_create_reply_forbidden_in_an_archived_ping
    stub_request(:post, "#{BASE_URL}/12345/internal/replies/1069479400.json").to_return(status: 403, body: "")

    assert_raises(Basecamp::ForbiddenError) { @account.internal.create_reply(recording_id: 1069479400, content: "Still here?") }
  end

  def test_get_time_zone_suggestion
    url = "https://3.basecampapi.com/12345/my/time_zone_suggestion.json"
    stub_request(:get, url).with(query: { device_time_zone_name: "Europe/London" }) \
      .to_return(status: 200, body: load_fixture("my/time_zone_suggestion.json").to_json, headers: { "Content-Type" => "application/json" })
    stub_request(:get, url).with(query: { device_time_zone_name: "Etc/UTC" }).to_return(status: 204)

    suggestion = @account.internal.get_time_zone_suggestion(device_time_zone_name: "Europe/London")

    assert_equal "London", suggestion["time_zone_name"]
    assert_equal "2027-03-28", suggestion["parts_on"]
    assert_nil @account.internal.get_time_zone_suggestion(device_time_zone_name: "Etc/UTC")
  end

  def test_get_time_zone_suggestion_not_found
    stub_request(:get, "https://3.basecampapi.com/12345/my/time_zone_suggestion.json") \
      .with(query: { device_time_zone_name: "Etc/UTC" }).to_return(status: 404)

    assert_raises(Basecamp::NotFoundError) { @account.internal.get_time_zone_suggestion(device_time_zone_name: "Etc/UTC") }
  end
end
