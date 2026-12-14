# frozen_string_literal: true

# Tests for the ProjectsService (generated from OpenAPI spec)
#
# Note: Generated services are spec-conformant:
# - Single-resource paths carry .json (get, update, trash)
# - Uses keyword argument project_id: instead of positional

require "test_helper"

class ProjectsServiceTest < Minitest::Test
  include TestHelper

  def setup
    @account = create_account_client(account_id: "12345")
  end

  def sample_project(id: 123, name: "Test Project", starred: false)
    {
      "id" => id,
      "name" => name,
      "description" => "A test project",
      "status" => "active",
      "start_date" => "2024-01-01",
      "end_date" => "2024-03-31",
      "star_url" => "https://3.basecampapi.com/12345/buckets/#{id}/stars.json",
      "bookmarked" => true,
      "starred" => starred
    }
  end

  def test_list_projects
    stub_get("/12345/projects.json", response_body: [ sample_project(starred: true), sample_project(id: 456, name: "Other") ])

    projects = @account.projects.list.to_a

    assert_equal 2, projects.length
    assert_equal "Test Project", projects[0]["name"]
    assert_equal "Other", projects[1]["name"]
    # starred implies bookmarked, never the reverse: the second project is pinned but unstarred.
    assert_equal [ true, true ], projects.map { |p| p["bookmarked"] }
    assert_equal [ true, false ], projects.map { |p| p["starred"] }
  end

  def test_list_projects_with_status_filter
    stub_request(:get, "https://3.basecampapi.com/12345/projects.json")
      .with(query: { status: "archived" })
      .to_return(status: 200, body: [ sample_project ].to_json)

    projects = @account.projects.list(status: "archived").to_a

    assert_equal 1, projects.length
  end

  def test_list_projects_forwards_explicit_active_status
    # active is a server-accepted alias of the unfiltered default.
    stub_request(:get, "https://3.basecampapi.com/12345/projects.json")
      .with(query: { status: "active" })
      .to_return(status: 200, body: [ sample_project ].to_json)

    projects = @account.projects.list(status: "active").to_a

    assert_equal 1, projects.length
  end

  def test_list_recent_projects
    # The recently-visited list is the standard projection plus bookmarked
    # only — the wire omits starred here (BC3 #13043).
    recent = [
      sample_project(id: 456, name: "Visited Last").except("starred"),
      sample_project(id: 123, name: "Visited First").except("starred").merge("bookmarked" => false)
    ]
    stub_get("/12345/my/recent_projects.json", response_body: recent)

    projects = @account.projects.list_recent_projects.to_a

    assert_equal 2, projects.length
    assert_equal [ 456, 123 ], projects.map { |p| p["id"] }
    assert_equal [ true, false ], projects.map { |p| p["bookmarked"] }
    assert projects.none? { |p| p.key?("starred") }
  end

  def test_list_recent_projects_forbidden
    stub_get("/12345/my/recent_projects.json", response_body: { error: "Forbidden" }, status: 403)

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.projects.list_recent_projects.to_a
    end

    assert_equal 403, error.http_status
  end

  def test_record_project_visit
    stub_post("/12345/projects/123/recent_visit.json", response_body: "", status: 204)

    result = @account.projects.record_project_visit(project_id: 123)

    assert_nil result
  end

  def test_record_project_visit_not_found
    # An inaccessible project answers 404; archived/trashed ones still 204.
    stub_post("/12345/projects/999/recent_visit.json", response_body: "", status: 404)

    error = assert_raises(Basecamp::NotFoundError) do
      @account.projects.record_project_visit(project_id: 999)
    end

    assert_equal 404, error.http_status
  end

  def test_join_project
    stub = stub_request(:post, "https://3.basecampapi.com/12345/buckets/123/admissions.json")
      .with { |request| request.body.to_s.empty? }
      .to_return(status: 201, body: "")

    result = @account.projects.join_project(project_id: 123)

    assert_nil result
    assert_requested stub
  end

  # A person who already has access gets a 302 to the project. No write's
  # redirect is followed, so the join raises an API error carrying 302: the
  # person is on the project either way.
  def test_join_project_already_on_project_is_a_302_api_error
    join = stub_request(:post, "https://3.basecampapi.com/12345/buckets/123/admissions.json")
      .to_return(status: 302, body: "", headers: { "Location" => "https://3.basecampapi.com/12345/projects/123" })
    followed = stub_request(:get, "https://3.basecampapi.com/12345/projects/123").to_return(status: 200, body: "{}")

    error = assert_raises(Basecamp::ApiError) do
      @account.projects.join_project(project_id: 123)
    end

    assert_equal 302, error.http_status
    assert_requested join, times: 1
    assert_not_requested followed
  end

  def test_join_project_not_found
    # A missing project, or one whose policy doesn't admit the person.
    stub_post("/12345/buckets/999/admissions.json", response_body: "", status: 404)

    error = assert_raises(Basecamp::NotFoundError) do
      @account.projects.join_project(project_id: 999)
    end

    assert_equal 404, error.http_status
  end

  def test_get_project
    # Generated service: /projects/{id}.json
    stub_get("/12345/projects/123.json", response_body: sample_project)

    project = @account.projects.get(project_id: 123)

    assert_equal 123, project["id"]
    assert_equal "Test Project", project["name"]
    assert_equal "2024-01-01", project["start_date"]
    assert_equal "2024-03-31", project["end_date"]
    assert_equal "https://3.basecampapi.com/12345/buckets/123/stars.json", project["star_url"]
    assert_equal true, project["bookmarked"]
    assert_equal false, project["starred"]
  end

  def test_create_project
    stub_post("/12345/projects.json", response_body: sample_project(id: 999, name: "New Project"))

    project = @account.projects.create(name: "New Project", description: "A description")

    assert_equal 999, project["id"]
    assert_equal "New Project", project["name"]
  end

  def test_update_project
    # Generated service: /projects/{id}.json
    stub_put("/12345/projects/123.json", response_body: sample_project(name: "Updated Name"))

    project = @account.projects.update(project_id: 123, name: "Updated Name")

    assert_equal "Updated Name", project["name"]
  end

  def test_trash_project
    # Generated service: /projects/{id}.json
    stub_delete("/12345/projects/123.json")

    result = @account.projects.trash(project_id: 123)

    assert_nil result
  end

  def test_archive_project
    stub_put("/12345/projects/123/status/archived.json", response_body: "", status: 204)

    result = @account.projects.archive(project_id: 123)

    assert_nil result
  end

  def test_unarchive_project
    stub_put("/12345/projects/123/status/active.json", response_body: "", status: 204)

    result = @account.projects.unarchive(project_id: 123)

    assert_nil result
  end

  # The admin pro pack can limit archiving to admins and the project's creator,
  # which bc3 answers with `head :forbidden`.
  def test_archive_project_forbidden
    stub_put("/12345/projects/123/status/archived.json", response_body: "", status: 403)

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.projects.archive(project_id: 123)
    end

    assert_equal 403, error.http_status
  end

  # The only behavioural evidence for ProjectLimitError. A 507 is an account
  # limit, so it maps to limit_exceeded and is NOT retryable — no backoff frees
  # a project slot (SPEC.md §6, step 11).
  def test_unarchive_project_at_project_limit
    stub_put(
      "/12345/projects/123/status/active.json",
      response_body: { error: "The project limit for this account has been reached." },
      status: 507
    )

    error = assert_raises(Basecamp::LimitExceededError) do
      @account.projects.unarchive(project_id: 123)
    end

    assert_equal 507, error.http_status
    assert_equal Basecamp::ErrorCode::LIMIT_EXCEEDED, error.code
    assert_not error.retryable, "an account limit is never retryable"
  end

  def test_get_project_includes_wallpaper
    wallpaper = { "url" => "https://3.basecampapi.com/12345/projects/123/wallpaper?v=1669139787", "mode" => "tile" }
    stub_get("/12345/projects/123.json", response_body: sample_project.merge("wallpaper" => wallpaper))

    project = @account.projects.get(project_id: 123)

    assert_equal wallpaper, project["wallpaper"]
  end

  def test_update_project_sends_wallpaper_mode
    stub = stub_request(:put, "#{BASE_URL}/12345/projects/123.json")
      .with(body: hash_including("name" => "Test Project", "wallpaper_mode" => "fill"))
      .to_return(status: 200, body: sample_project.to_json, headers: { "Content-Type" => "application/json" })

    @account.projects.update(project_id: 123, name: "Test Project", wallpaper_mode: "fill")

    assert_requested stub
  end

  def test_update_project_sends_color_purpose_and_timesheet_enabled
    stub = stub_request(:put, "#{BASE_URL}/12345/projects/123.json")
      .with(body: { "name" => "Test Project", "color" => "", "purpose" => "team", "timesheet_enabled" => false })
      .to_return(status: 200, body: sample_project.to_json, headers: { "Content-Type" => "application/json" })

    @account.projects.update(project_id: 123, name: "Test Project", color: "", purpose: "team", timesheet_enabled: false)

    assert_requested stub
  end

  def test_create_project_sends_color_purpose_admissions_timesheet_and_wallpaper_mode
    body = { "name" => "Launch", "color" => "aqua", "purpose" => "topic", "admissions" => "employee",
      "timesheet_enabled" => true, "wallpaper_mode" => "tile" }
    stub = stub_request(:post, "#{BASE_URL}/12345/projects.json")
      .with(body: body)
      .to_return(status: 201, body: sample_project.to_json, headers: { "Content-Type" => "application/json" })

    @account.projects.create(name: "Launch", color: "aqua", purpose: "topic", admissions: "employee",
      timesheet_enabled: true, wallpaper_mode: "tile")

    assert_requested stub
  end

  def test_update_project_wallpaper_sends_multipart_with_mode
    stub = stub_request(:put, "#{BASE_URL}/12345/projects/123/wallpaper.json")
      .with(query: { "mode" => "tile" }) do |request|
        request.headers["Content-Type"].start_with?("multipart/form-data; boundary=") &&
          request.body.match?(/name="wallpaper"; filename="beach\.webp".*fake-webp-data/m)
      end
      .to_return(status: 204)

    result = @account.projects.update_project_wallpaper(
      project_id: 123, io: "fake-webp-data", filename: "beach.webp", content_type: "image/webp", mode: "tile"
    )

    assert_nil result
    assert_requested stub
  end

  def test_update_project_wallpaper_omits_mode_when_absent
    stub = stub_request(:put, "#{BASE_URL}/12345/projects/123/wallpaper.json").to_return(status: 204)

    @account.projects.update_project_wallpaper(
      project_id: 123, io: StringIO.new("data"), filename: "beach.png", content_type: "image/png"
    )

    assert_requested stub
  end

  def test_update_project_wallpaper_refused_format
    stub_request(:put, "#{BASE_URL}/12345/projects/123/wallpaper.json")
      .to_return(
        status: 422,
        body: { error: "Wallpaper is not an allowed image type" }.to_json,
        headers: { "Content-Type" => "application/json" }
      )

    error = assert_raises(Basecamp::ValidationError) do
      @account.projects.update_project_wallpaper(
        project_id: 123, io: "not an image", filename: "a.txt", content_type: "text/plain"
      )
    end

    assert_equal 422, error.http_status
  end

  def test_remove_project_wallpaper
    stub = stub_delete("/12345/projects/123/wallpaper.json")

    assert_nil @account.projects.remove_project_wallpaper(project_id: 123)
    assert_requested stub
  end

  def test_remove_project_wallpaper_forbidden
    stub_request(:delete, "#{BASE_URL}/12345/projects/123/wallpaper.json")
      .to_return(status: 403, body: { error: "Access denied" }.to_json, headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.projects.remove_project_wallpaper(project_id: 123)
    end

    assert_equal 403, error.http_status
  end
  def test_update_project_logo_sends_multipart
    stub = stub_request(:put, "#{BASE_URL}/12345/projects/123/logo.json")
      .with do |request|
        request.headers["Content-Type"].start_with?("multipart/form-data; boundary=") &&
          request.body.match?(/name="logo"; filename="beach\.webp".*fake-webp-data/m)
      end
      .to_return(status: 204)

    result = @account.projects.update_project_logo(
      project_id: 123, io: "fake-webp-data", filename: "beach.webp", content_type: "image/webp"
    )

    assert_nil result
    assert_requested stub
  end

  def test_update_project_logo_omits_mode_when_absent
    stub = stub_request(:put, "#{BASE_URL}/12345/projects/123/logo.json").to_return(status: 204)

    @account.projects.update_project_logo(
      project_id: 123, io: StringIO.new("data"), filename: "beach.png", content_type: "image/png"
    )

    assert_requested stub
  end

  def test_update_project_logo_refused_format
    stub_request(:put, "#{BASE_URL}/12345/projects/123/logo.json")
      .to_return(
        status: 422,
        body: { error: "Logo is not an allowed image type" }.to_json,
        headers: { "Content-Type" => "application/json" }
      )

    error = assert_raises(Basecamp::ValidationError) do
      @account.projects.update_project_logo(
        project_id: 123, io: "not an image", filename: "a.txt", content_type: "text/plain"
      )
    end

    assert_equal 422, error.http_status
  end

  def test_remove_project_logo
    stub = stub_delete("/12345/projects/123/logo.json")

    assert_nil @account.projects.remove_project_logo(project_id: 123)
    assert_requested stub
  end

  def test_remove_project_logo_forbidden
    stub_request(:delete, "#{BASE_URL}/12345/projects/123/logo.json")
      .to_return(status: 403, body: { error: "Access denied" }.to_json, headers: { "Content-Type" => "application/json" })

    error = assert_raises(Basecamp::ForbiddenError) do
      @account.projects.remove_project_logo(project_id: 123)
    end

    assert_equal 403, error.http_status
  end

  def directory_entry(id, name, color: nil)
    {
      "id" => id, "status" => "active", "name" => name, "description" => "", "purpose" => "topic",
      "clients_enabled" => false,
      "app_url" => "https://3.basecamp.com/12345/projects/#{id}",
      "bookmark_url" => "https://3.basecampapi.com/12345/my/bookmarks/BAh#{id}.json",
      "star_url" => "https://3.basecampapi.com/12345/buckets/#{id}/stars.json",
      "bookmarked" => false, "color" => color, "can_join" => true
    }
  end

  def test_list_projects_directory_follows_links_and_forwards_filters
    url = "#{BASE_URL}/12345/projects/directory.json"
    filters = { "name_filter" => "Launch", "show_archived_and_trashed" => "true" }
    stub_request(:get, url).with(query: filters)
      .to_return(status: 200, body: [ directory_entry(1, "Launch plan", color: "blue"), directory_entry(2, "Launch party") ].to_json,
                 headers: { "Content-Type" => "application/json", "X-Total-Count" => "3",
                            "Link" => "<#{url}?name_filter=Launch&show_archived_and_trashed=true&page=2>; rel=\"next\"" })
    stub_request(:get, url).with(query: filters.merge("page" => "2"))
      .to_return(status: 200, body: [ directory_entry(3, "Launch site") ].to_json, headers: { "Content-Type" => "application/json" })

    enum = @account.projects.list_projects_directory(name_filter: "Launch", show_archived_and_trashed: true)
    entries = enum.to_a

    assert_equal [ 1, 2, 3 ], entries.map { |e| e["id"] }
    assert_equal "blue", entries[0]["color"]
    # color is required and nullable: an uncolored project sends an explicit null.
    assert entries[1].key?("color")
    assert_nil entries[1]["color"]
    assert_not enum.meta.truncated
    assert_requested :get, url, query: filters.merge("page" => "2"), times: 1
  end

  def test_list_projects_directory_sends_inactive_view
    url = "#{BASE_URL}/12345/projects/directory.json"
    stub_request(:get, url).with(query: { "view" => "inactive" })
      .to_return(status: 200, body: [ directory_entry(4, "Old launch") ].to_json, headers: { "Content-Type" => "application/json" })

    entries = @account.projects.list_projects_directory(view: "inactive").to_a

    assert_equal [ 4 ], entries.map { |e| e["id"] }
    assert_requested :get, url, query: { "view" => "inactive" }, times: 1
  end

  def test_list_projects_directory_not_found
    stub_get("/12345/projects/directory.json", status: 404, response_body: { "error" => "Not found" })

    assert_raises(Basecamp::NotFoundError) { @account.projects.list_projects_directory.to_a }
  end

  def test_get_home
    folder = {
      "id" => 9001, "name" => "Client work", "type" => "Stack",
      "created_at" => "2026-07-27T10:16:49.312Z", "updated_at" => "2026-07-27T10:16:49.325Z",
      "bucket_ids" => [ 456 ], "is_emoji_only_name" => false,
      "star_url" => "https://3.basecampapi.com/12345/buckets/9001/stars.json",
      "gauges_url" => nil, "color" => nil, "image_url" => nil,
      "url" => "https://3.basecampapi.com/12345/stacks/9001.json", "bookmarked" => true
    }
    stub_get("/12345/home.json", response_body: {
      "projects" => [ sample_project(starred: true), sample_project(id: 456, name: "Other") ],
      "stacks" => [ folder ],
      "ordered_root_bucket_ids" => [ 123, 9001 ]
    })

    home = @account.projects.get_home

    assert_equal [ 123, 456 ], home["projects"].map { |p| p["id"] }
    assert_equal "Stack", home["stacks"].first["type"]
    assert_equal [ 456 ], home["stacks"].first["bucket_ids"]
    assert_equal true, home["stacks"].first["bookmarked"]
    assert_equal [ 123, 9001 ], home["ordered_root_bucket_ids"]
  end

  def test_get_home_not_found
    stub_get("/12345/home.json", status: 404, response_body: { "error" => "Not found" })

    assert_raises(Basecamp::NotFoundError) { @account.projects.get_home }
  end

  def test_get_home_reads_color_people_and_all_access
    projects = load_fixture("projects/list.json")
    stub_get("/12345/home.json", response_body: {
      "projects" => projects, "stacks" => [], "ordered_root_bucket_ids" => projects.map { |p| p["id"] }
    })

    assert_color_people_and_all_access @account.projects.get_home["projects"]
  end

  def test_list_projects_reads_color_people_and_all_access
    stub_get("/12345/projects.json", response_body: load_fixture("projects/list.json"))

    assert_color_people_and_all_access @account.projects.list.to_a
  end

  def test_get_project_reads_color_people_and_all_access
    stub_get("/12345/projects/2085958499.json", response_body: load_fixture("projects/get.json"))

    project = @account.projects.get(project_id: 2085958499)

    assert_equal "blue", project["color"]
    assert_equal false, project["all_access"]
    assert_equal 3, project["people"]["team"]["count"]
    assert_equal [ "Annie Bryan", "Cheryl Walters", "Jared Davis" ], project["people"]["team"]["sample"].map { |p| p["name"] }
  end

  def test_project_type_reads_color_people_and_all_access
    colored, uncolored = load_fixture("projects/list.json").map { |p| Basecamp::Types::Project.new(p) }

    assert_equal [ "blue", false ], [ colored.color, colored.all_access ]
    assert_equal 1049715938, colored.people.team.sample.first.id
    assert_nil uncolored.color
    assert_equal true, uncolored.all_access

    unsent = Basecamp::Types::Project.new(sample_project)
    assert_nil unsent.color
    assert_nil unsent.people
    assert_nil unsent.all_access
  end

  def assert_color_people_and_all_access(projects)
    assert_equal [ "blue", nil ], projects.map { |p| p.fetch("color") }
    assert_equal [ false, true ], projects.map { |p| p["all_access"] }
    assert_equal [ 3, 1 ], projects.map { |p| p["people"]["team"]["count"] }
    annie = projects.last["people"]["team"]["sample"].first
    assert_equal [ 1049715938, "Annie Bryan" ], annie.values_at("id", "name")
    assert_match %r{/avatar\z}, annie["avatar_url"]
  end

  def test_star_bucket_posts_to_stars
    stub = stub_request(:post, "https://3.basecampapi.com/12345/buckets/5/stars.json").to_return(status: 204)

    assert_nil @account.projects.star_bucket(bucket_id: 5)
    assert_requested stub, times: 1
  end

  def test_star_bucket_raises_on_403_when_the_account_cannot_pin
    stub_request(:post, "https://3.basecampapi.com/12345/buckets/5/stars.json")
      .to_return(status: 403, body: { "error" => "Forbidden" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::ForbiddenError) { @account.projects.star_bucket(bucket_id: 5) }
  end

  def test_unstar_bucket_deletes_stars
    stub = stub_request(:delete, "https://3.basecampapi.com/12345/buckets/5/stars.json").to_return(status: 204)

    assert_nil @account.projects.unstar_bucket(bucket_id: 5)
    assert_requested stub, times: 1
  end

  def test_unstar_bucket_raises_on_404
    stub_request(:delete, "https://3.basecampapi.com/12345/buckets/5/stars.json")
      .to_return(status: 404, body: { "error" => "Not found" }.to_json, headers: { "Content-Type" => "application/json" })

    assert_raises(Basecamp::NotFoundError) { @account.projects.unstar_bucket(bucket_id: 5) }
  end
end
