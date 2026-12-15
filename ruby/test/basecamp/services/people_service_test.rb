# frozen_string_literal: true

# Tests for the PeopleService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - me() renamed to my_profile()
# - list_project_people() renamed to list_for_project()
# - list_assignable() added (was in ReportsService)

require "test_helper"

class PeopleServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def sample_person(id: 1, name: "Test User")
    {
      "id" => id,
      "name" => name,
      "email_address" => "#{name.downcase.tr(" ", ".")}@example.com",
      "admin" => false
    }
  end

  def test_list
    people = [ sample_person, sample_person(id: 2, name: "Another User") ]
    stub_get("/12345/people.json", response_body: people)

    result = @account.people.list.to_a

    assert_equal 2, result.length
    assert_equal "Test User", result[0]["name"]
  end

  def test_get
    stub_get("/12345/people/1.json", response_body: sample_person)

    result = @account.people.get(person_id: 1)

    assert_equal 1, result["id"]
    assert_equal "Test User", result["name"]
  end

  def test_get_carries_dates_away_and_removal
    stub_get("/12345/people/1.json", response_body: load_fixture("people/get-out-of-office.json"))
    stub_get("/12345/people/2.json",
      response_body: sample_person(id: 2).merge("tombstoned_at" => "2026-05-28T17:22:27.508Z"))

    away = @account.people.get(person_id: 1)
    removed = @account.people.get(person_id: 2)

    assert_equal({ "start_date" => "Sep 01", "end_date" => "Oct 10", "back_on_date" => "Oct 11" }, away["out_of_office"])
    assert_nil away["tombstoned_at"]
    assert_equal "2026-05-28T17:22:27.508Z", removed["tombstoned_at"]
    assert_nil removed["out_of_office"]

    typed = Basecamp::Types::Person.new(away)
    assert_equal "Oct 11", typed.out_of_office.back_on_date
  end

  def test_my_profile
    me = sample_person(id: 99, name: "Current User")
    stub_get("/12345/my/profile.json", response_body: me)

    result = @account.people.my_profile

    assert_equal 99, result["id"]
    assert_equal "Current User", result["name"]
  end

  def test_list_pingable
    people = [ sample_person, sample_person(id: 3, name: "Pingable User") ]
    stub_get("/12345/circles/people.json", response_body: people)

    result = @account.people.list_pingable.to_a

    assert_equal 2, result.length
  end

  def test_list_for_project
    people = [ sample_person(id: 5, name: "Project Member") ]
    stub_get("/12345/projects/100/people.json", response_body: people)

    result = @account.people.list_for_project(project_id: 100).to_a

    assert_equal 1, result.length
    assert_equal "Project Member", result[0]["name"]
  end

  def test_update_project_access
    stub_put("/12345/projects/100/people/users.json", response_body: {})

    result = @account.people.update_project_access(
      project_id: 100,
      grant: [ 1, 2 ],
      revoke: [ 3 ]
    )

    # Generated service returns parsed JSON (empty hash for empty response)
    assert_kind_of Hash, result
  end

  def test_list_assignable
    people = [
      sample_person(id: 1, name: "Jane Doe"),
      sample_person(id: 2, name: "John Smith")
    ]
    stub_get("/12345/reports/todos/assigned.json", response_body: people)

    result = @account.people.list_assignable

    assert_kind_of Array, result
    assert_equal 2, result.length
  end

  def test_get_out_of_office
    stub_get("/12345/people/1/out_of_office.json", response_body: {
      "person" => {
        "id" => 1049715913,
        "name" => "Victor Cooper",
        "avatar_url" => "https://example.com/avatar"
      },
      "enabled" => true,
      "ongoing" => true,
      "start_date" => "2026-07-20",
      "end_date" => "2026-07-26",
      "back_on_date" => "2026-07-27"
    })

    result = @account.people.get_out_of_office(person_id: 1)

    assert result["enabled"]
    assert result["ongoing"]
    assert_equal "2026-07-20", result["start_date"]
    assert_equal "2026-07-26", result["end_date"]
    assert_equal "2026-07-27", result["back_on_date"]
    assert_equal "https://example.com/avatar", result["person"]["avatar_url"]
  end

  def test_get_out_of_office_disabled_omits_dates
    # person_minimal always renders all three keys, even when out of office is
    # disabled (#659).
    stub_get("/12345/people/1/out_of_office.json", response_body: {
      "person" => { "id" => 1049715913, "name" => "Victor Cooper",
                    "avatar_url" => "https://example.com/avatar" },
      "enabled" => false,
      "ongoing" => false
    })

    result = @account.people.get_out_of_office(person_id: 1)

    assert_not result["enabled"]
    assert_not result["ongoing"]
    assert_not result.key?("start_date")
    assert_not result.key?("end_date")
    assert_not result.key?("back_on_date")
  end

  def test_update_project_client_access
    stub_put("/12345/projects/100/people/client_users.json", response_body: {
      "granted" => [ sample_person(id: 444, name: "Annie Bryan").merge("client" => true) ],
      "revoked" => [ sample_person(id: 333, name: "Former Client").merge("client" => true) ]
    })

    result = @account.people.update_project_client_access(
      project_id: 100,
      revoke: [ 333 ],
      create: [ { email_address: "annie@example.com", company_name: "Springfield Elementary" } ]
    )

    assert_requested(:put, "https://3.basecampapi.com/12345/projects/100/people/client_users.json") do |req|
      JSON.parse(req.body) == {
        "revoke" => [ 333 ],
        "create" => [ { "email_address" => "annie@example.com", "company_name" => "Springfield Elementary" } ]
      }
    end
    assert_equal [ 444 ], result["granted"].map { |person| person["id"] }
    assert result["granted"].first["client"]
    assert_equal [ 333 ], result["revoked"].map { |person| person["id"] }
  end

  def test_update_project_client_access_forbidden_until_clients_enabled
    stub_request(:put, "https://3.basecampapi.com/12345/projects/100/people/client_users.json")
      .to_return(status: 403, body: "")

    assert_raises(Basecamp::ForbiddenError) do
      @account.people.update_project_client_access(project_id: 100, grant: [ 111 ])
    end
  end

  def test_update_project_client_access_rejects_an_invalid_row
    stub_request(:put, "https://3.basecampapi.com/12345/projects/100/people/client_users.json")
      .to_return(status: 422,
                 body: { "errors" => [ { "email_address" => "not-an-address", "messages" => [ "Email address must be valid" ] } ] }.to_json,
                 headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ValidationError) do
      @account.people.update_project_client_access(
        project_id: 100,
        create: [ { email_address: "annie@example.com" }, { email_address: "not-an-address" } ]
      )
    end
    assert_equal 422, error.http_status
    assert_equal "not-an-address: Email address must be valid", error.message
    assert_equal({ "not-an-address" => [ "Email address must be valid" ] }, error.field_errors)
  end

  def test_update_project_client_access_seat_limit
    stub_request(:put, "https://3.basecampapi.com/12345/projects/100/people/client_users.json")
      .to_return(status: 429, body: "")

    error = assert_raises(Basecamp::RateLimitError) do
      @account.people.update_project_client_access(project_id: 100, create: [ { email_address: "annie@example.com" } ])
    end
    assert_equal 429, error.http_status
  end

  def test_enable_project_clients
    stub_post("/12345/projects/100/client_enablement.json", response_body: { "clients_enabled" => true }, status: 200)

    result = @account.people.enable_project_clients(project_id: 100)

    assert_requested(:post, "https://3.basecampapi.com/12345/projects/100/client_enablement.json")
    assert_equal true, result["clients_enabled"]
  end

  def test_enable_project_clients_forbidden_when_project_cannot_have_clients
    stub_request(:post, "https://3.basecampapi.com/12345/projects/100/client_enablement.json")
      .to_return(status: 403, body: "")

    assert_raises(Basecamp::ForbiddenError) do
      @account.people.enable_project_clients(project_id: 100)
    end
  end

  def test_disable_project_clients
    stub_request(:delete, "https://3.basecampapi.com/12345/projects/100/client_enablement.json")
      .to_return(status: 200, body: { "clients_enabled" => false }.to_json,
                 headers: { "Content-Type" => "application/json" })

    result = @account.people.disable_project_clients(project_id: 100)

    assert_equal false, result["clients_enabled"]
  end

  def test_disable_project_clients_forbidden_while_clients_remain
    stub_request(:delete, "https://3.basecampapi.com/12345/projects/100/client_enablement.json")
      .to_return(status: 403, body: "")

    assert_raises(Basecamp::ForbiddenError) do
      @account.people.disable_project_clients(project_id: 100)
    end
  end

  def test_update_my_avatar_sends_one_avatar_file_part
    captured = nil
    stub = stub_request(:put, "#{BASE_URL}/12345/my/avatar.json")
      .with { |request| captured = request }
      .to_return(status: 204)

    result = @account.people.update_my_avatar(io: "avatar-bytes", filename: "me.png", content_type: "image/png")

    assert_nil result
    assert_requested stub
    assert_match %r{\Amultipart/form-data; boundary=}, captured.headers["Content-Type"]
    dispositions = captured.body.scan(/Content-Disposition: form-data; name="([^"]+)"/).flatten
    assert_equal [ "avatar" ], dispositions
    assert_match(/name="avatar"; filename="me\.png"\r\nContent-Type: image\/png\r\n\r\navatar-bytes\r\n/, captured.body)
  end

  def test_update_my_avatar_refused_image
    stub_request(:put, "#{BASE_URL}/12345/my/avatar.json")
      .to_return(
        status: 422,
        body: { error: "Avatar is not an allowed image type" }.to_json,
        headers: { "Content-Type" => "application/json" }
      )

    error = assert_raises(Basecamp::ValidationError) do
      @account.people.update_my_avatar(io: "not an image", filename: "a.txt", content_type: "text/plain")
    end

    assert_equal 422, error.http_status
  end

  def test_delete_my_avatar
    stub = stub_request(:delete, "#{BASE_URL}/12345/my/avatar.json").to_return(status: 204)

    assert_nil @account.people.delete_my_avatar
    assert_requested stub
  end

  def test_delete_my_avatar_forbidden
    stub_request(:delete, "#{BASE_URL}/12345/my/avatar.json")
      .to_return(status: 403, body: { error: "Access denied" }.to_json, headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.people.delete_my_avatar
    end

    assert_equal 403, error.http_status
  end

  # The project people-picker (BC3 #15048). BC3 reads each flag only as the
  # string "true".
  def test_list_project_autocompletables
    stub_request(:get, "#{BASE_URL}/12345/autocompletables/buckets/2085958499/people.json")
      .with(query: { "people_scope" => "team_users", "include_groups" => "true",
                     "exclude_agents" => "true", "mentionable" => "true" })
      .to_return(status: 200, body: load_fixture("people/autocompletables.json").to_json,
                 headers: { "Content-Type" => "application/json" })

    _, person, group = @account.people.list_project_autocompletables(
      project_id: 2085958499, people_scope: "team_users", include_groups: true, exclude_agents: true, mentionable: true
    )

    assert_equal 1049715938, person["value"]
    assert_equal "gid://bc3/Person/1049715938", person.dig("mentionable", "gid")
    assert_equal "Dec 21", person.dig("out_of_office", "back_on_date")
    assert_equal "group", group["type"]
    assert_equal "1049715913,1049715938", group["value"]
    assert_nil group["rank"]
  end

  def test_list_project_autocompletables_raises_not_found
    stub_request(:get, "#{BASE_URL}/12345/autocompletables/buckets/1/people.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) { @account.people.list_project_autocompletables(project_id: 1) }
  end
end
