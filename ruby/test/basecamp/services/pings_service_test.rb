# frozen_string_literal: true

# Tests for the PingsService (generated from OpenAPI spec)
#
# A Ping is a direct chat or a named group. Its id is the id of the
# bucket that holds it (bucket type "Circle", also the wire path), which is the
# `bucket.id` a Ping's recordings carry.

require "test_helper"

class PingsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def test_list
    stub_get("/12345/circles.json", response_body: load_fixture("pings/list.json"))

    pings = @account.pings.list
    group, direct = pings

    assert_equal 2, pings.length
    assert_equal 2085958600, group["id"]
    assert_equal "Launch crew", group["title"]
    assert_equal true, group["named"]
    assert_equal [ "Annie Bryan", "Cheryl Walters" ], group["people"].map { |p| p["name"] }
    assert_equal false, direct["named"]
  end

  def test_list_empty
    stub_get("/12345/circles.json", response_body: [])

    assert_equal [], @account.pings.list
  end

  def test_list_forbidden_when_pings_are_disabled
    stub_get("/12345/circles.json", status: 403, response_body: { "error" => "Pings have been disabled" })

    assert_raises(Basecamp::ForbiddenError) { @account.pings.list }
  end

  def test_get
    stub_get("/12345/circles/2085958600.json", response_body: load_fixture("pings/get.json"))

    ping = @account.pings.get(ping_id: 2085958600)

    assert_equal 2085958600, ping["id"]
    assert_equal "https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600.json", ping["room_url"]
    assert_equal 2, ping["people"].length
  end

  def test_get_not_found
    stub_get("/12345/circles/999.json", status: 404, response_body: { "error" => "Record not found" })

    assert_raises(Basecamp::NotFoundError) { @account.pings.get(ping_id: 999) }
  end

  def test_get_forbidden_when_pings_are_disabled
    stub_get("/12345/circles/1.json", status: 403, response_body: { "error" => "Pings have been disabled" })

    assert_raises(Basecamp::ForbiddenError) { @account.pings.get(ping_id: 1) }
  end

  def test_create
    stub = stub_post("/12345/circles.json", response_body: load_fixture("pings/get.json"))
      .with(body: { user_ids: [ 1049715915, 1049715916 ], new_group: true }.to_json)

    ping = @account.pings.create(user_ids: [ 1049715915, 1049715916 ], new_group: true)

    assert_equal 2085958600, ping["id"]
    assert_requested(stub)
  end

  def test_create_omits_new_group_unless_set
    stub = stub_post("/12345/circles.json", response_body: load_fixture("pings/get.json"))
      .with(body: { user_ids: [ 1049715915 ] }.to_json)

    @account.pings.create(user_ids: [ 1049715915 ])

    assert_requested(stub)
  end

  def test_create_unprocessable
    stub_request(:post, "#{BASE_URL}/12345/circles.json").to_return(status: 422, body: "")

    assert_raises(Basecamp::ValidationError) { @account.pings.create(user_ids: [ 42 ]) }
  end

  # The Pings people-picker. `value` is what the picker sends back, and its
  # JSON type follows `type`: an integer person id, a "1,2,3" id list for a
  # group, "circle:<id>" for an existing Ping.
  def autocompletables
    [
      {
        "type" => "person", "value" => 1049715915, "name" => "Annie Bryan",
        "avatar_url" => "https://3.basecamp-static.com/195539477/people/1049715915/avatar",
        "rank" => 1, "client" => false, "agent" => false, "employee" => true,
        "company_id" => 1033447817, "company_name" => "Honcho Design",
        "mentionable" => { "sgid" => "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL1BlcnNvbi8xMDQ5NzE1OTE1--aabbccdd",
                           "gid" => "gid://bc3/Person/1049715915", "name" => "Annie Bryan", "type" => "person" },
        # Display strings localized for the viewer, not ISO dates.
        "out_of_office" => { "start_date" => "Dec 10", "end_date" => "Dec 12", "back_on_date" => "Dec 15" }
      },
      {
        "type" => "group", "value" => "1049715915,1049715916", "name" => "Design (2)",
        "avatar_url" => "https://3.basecamp-static.com/195539477/groups/avatar", "rank" => 2
      },
      {
        "type" => "circle", "value" => "circle:2085958600", "name" => "Launch crew (3)",
        "avatar_url" => "https://3.basecamp-static.com/195539477/circles/2085958600/avatar", "rank" => 2,
        "description" => "Annie Bryan, Cheryl Walters", "url" => "/195539477/circles/2085958600"
      }
    ]
  end

  def test_list_ping_autocompletables
    stub_request(:get, "#{BASE_URL}/12345/autocompletables/circles/people.json")
      .with(query: { "include_circle_entries" => "true", "include_unnamed_circles" => "true" })
      .to_return(status: 200, body: autocompletables.to_json, headers: { "Content-Type" => "application/json" })

    person, group, circle = @account.pings.list_ping_autocompletables(include_circle_entries: true, include_unnamed_circles: true)

    assert_equal 1049715915, person["value"]
    assert_kind_of Integer, person["value"]
    assert_equal "gid://bc3/Person/1049715915", person.dig("mentionable", "gid")
    assert_equal "Dec 15", person.dig("out_of_office", "back_on_date")
    assert_equal 1, person["rank"]
    assert_equal "group", group["type"]
    assert_equal "1049715915,1049715916", group["value"]
    assert_equal "circle:2085958600", circle["value"]
  end

  def test_list_ping_autocompletables_forbidden_when_pings_are_disabled
    stub_request(:get, "#{BASE_URL}/12345/autocompletables/circles/people.json")
      .with(query: { "people_only" => "true" })
      .to_return(status: 403, body: { "error" => "Pings have been disabled" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::ForbiddenError) { @account.pings.list_ping_autocompletables(people_only: true) }
  end

  def test_get_matching_ping_groups
    request = stub_request(:get, "#{BASE_URL}/12345/my/sidebar/circles/group_matches.json?person_ids%5B%5D=1049715915&person_ids%5B%5D=1049715916")
      .to_return(status: 200, body: load_fixture("pings/matching_groups.json").to_json, headers: { "Content-Type" => "application/json" })

    groups = @account.pings.get_matching_ping_groups(person_ids: [ 1049715915, 1049715916 ])

    assert_requested request
    assert_equal true, groups["forkable"]
    named, unnamed = groups["matches"]
    assert_equal [ 2085958600, true ], named.values_at("id", "named")
    assert_equal [ "Annie Bryan", "Cheryl Walters" ], named["people"].map { |p| p["name"] }
    assert_equal false, unnamed["named"]
    assert_not unnamed.key?("image_url")
  end

  def test_get_matching_ping_groups_forbidden_when_the_caller_cannot_ping
    stub_request(:get, "#{BASE_URL}/12345/my/sidebar/circles/group_matches.json")
      .with(query: hash_including({}))
      .to_return(status: 403)

    assert_raises(Basecamp::ForbiddenError) { @account.pings.get_matching_ping_groups(person_ids: [ 1049715915 ]) }
  end
end
