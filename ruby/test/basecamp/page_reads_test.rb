# frozen_string_literal: true

# Page siblings of link-paginated operations (SPEC section 8, "Single-Page
# Reads"): one request per call, that page's items, and a continuation string
# the caller can persist and hand back.

require "test_helper"

class PageReadsTest < Minitest::Test
  include TestHelper

  ORIGIN = "https://3.basecampapi.com"
  PROJECTS_URL = "#{ORIGIN}/12345/projects.json"
  PROGRESS_URL = "#{ORIGIN}/12345/reports/users/progress/456.json"

  def setup
    # Only this test's requests: a test elsewhere that skipped WebMock's reset
    # would otherwise leave its requests in the registry for the
    # zero-request assertions below to count.
    WebMock::RequestRegistry.instance.reset!
    @account = create_account_client(account_id: "12345")
  end

  def json_headers(extra = {})
    { "Content-Type" => "application/json" }.merge(extra)
  end

  def projects(*ids)
    ids.map { |id| { "id" => id, "name" => "Project #{id}" } }
  end

  # -- projects.list_page ------------------------------------------------------

  def test_first_page_returns_items_continuation_and_total_count
    first = stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1, 2).to_json,
      headers: json_headers("Link" => "</12345/projects.json?page=2>; rel=\"next\"", "X-Total-Count" => "75")
    )
    second = stub_request(:get, "#{PROJECTS_URL}?page=2").to_return(status: 200, body: projects(3).to_json, headers: json_headers)

    page = @account.projects.list_page

    assert_kind_of Basecamp::Page, page
    assert_equal [ 1, 2 ], page.items.map { |p| p["id"] }
    assert_equal "#{PROJECTS_URL}?page=2", page.next
    assert_kind_of String, page.next
    assert_equal 75, page.total_count
    assert page.has_next?
    assert_requested first, times: 1
    assert_not_requested second
  end

  def test_last_page_has_no_continuation_and_nil_total_count
    stub_request(:get, PROJECTS_URL).to_return(status: 200, body: projects(1).to_json, headers: json_headers)

    page = @account.projects.list_page

    assert_equal 1, page.items.size
    assert_nil page.next
    assert_nil page.total_count, "an absent X-Total-Count is nil, not ListMeta's 0"
    assert_not page.has_next?
  end

  def test_relative_next_link_resolves_against_the_response_url
    stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1).to_json, headers: json_headers("Link" => "<projects.json?page=2>; rel=\"next\"")
    )

    assert_equal "#{PROJECTS_URL}?page=2", @account.projects.list_page.next
  end

  def test_following_a_continuation_sends_one_request_to_that_url_verbatim
    continuation = "#{PROJECTS_URL}?page=2&status=archived"
    stub_request(:get, PROJECTS_URL).to_return(status: 500)
    followed = stub_request(:get, continuation).to_return(status: 200, body: projects(3).to_json, headers: json_headers)

    # The filter is ignored: the continuation already carries the walk's query.
    page = @account.projects.list_page(status: "trashed", continuation: continuation.dup)

    assert_requested followed, times: 1
    assert_not_requested :get, PROJECTS_URL
    assert_equal [ 3 ], page.map { |p| p["id"] }
    assert_nil page.next
  end

  # SPEC §8 step 2c: a continuation on the configured origin is followed only
  # on the path this call's arguments build.
  def test_continuation_for_another_path_is_refused_before_any_request
    [
      "#{ORIGIN}/12345/people.json?page=2",              # another operation
      "#{ORIGIN}/99999/projects.json?page=2",            # another account
      "#{ORIGIN}/12345/reports/users/progress/1.json?page=2" # another person
    ].each do |continuation|
      error = assert_raises(Basecamp::UsageError) do
        if continuation.include?("progress")
          @account.reports.person_progress_page(person_id: 456, continuation: continuation)
        else
          @account.projects.list_page(continuation: continuation)
        end
      end
      assert_match(/another list/, error.message)
    end

    assert_not_requested :any, /basecampapi/
  end

  # A continuation carries the query, so a page sibling's required query
  # parameters are needed only for the first page.
  def test_a_continuation_needs_no_required_query_parameter
    continuation = "#{ORIGIN}/12345/search.json?q=hello&page=2"
    followed = stub_request(:get, continuation).to_return(status: 200, body: [].to_json, headers: json_headers)

    @account.search.search_page(continuation: continuation)

    assert_requested followed, times: 1
    error = assert_raises(Basecamp::UsageError) { @account.search.search_page }
    assert_match(/q is required unless a continuation is given/, error.message)
    assert_raises(Basecamp::UsageError) { @account.recordings.list_page(continuation: "") }
    # A continuation that isn't a String is a usage error, not a NoMethodError.
    assert_raises(Basecamp::UsageError) { @account.search.search_page(continuation: 42) }
  end

  def test_non_positive_page_is_not_sent
    stub = stub_request(:get, PROJECTS_URL).to_return(status: 200, body: projects(1).to_json, headers: json_headers)

    [ 0, -1 ].each { |page| @account.projects.list_page(page: page) }

    assert_requested stub, times: 2
    assert_not_requested :get, /page=/
  end

  def test_walk_does_not_send_a_non_positive_page
    stub = stub_request(:get, PROJECTS_URL).to_return(status: 200, body: projects(1).to_json, headers: json_headers)

    [ 0, -1, "0" ].each { |page| assert_equal [ 1 ], @account.projects.list(page: page).map { |p| p["id"] } }

    assert_requested stub, times: 3
    assert_not_requested :get, /page=/
  end

  # Faraday follows no redirect, so a 3xx reaches the page read. It fails as its
  # status, never parsed as a page: the body and Link here are what a walk that
  # decoded it would have continued on.
  def redirect_response
    {
      status: 302, body: projects(99).to_json,
      headers: json_headers("Location" => "https://other.example.com/12345/projects.json?page=2",
        "Link" => "<#{PROJECTS_URL}?page=3>; rel=\"next\"", "X-Request-Id" => "req-302", "Retry-After" => "7")
    }
  end

  def test_walk_raises_on_a_later_page_redirect
    stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1).to_json, headers: json_headers("Link" => "<#{PROJECTS_URL}?page=2>; rel=\"next\"")
    )
    stub_request(:get, "#{PROJECTS_URL}?page=2").to_return(redirect_response)
    third = stub_request(:get, "#{PROJECTS_URL}?page=3").to_return(status: 200, body: projects(3).to_json, headers: json_headers)

    error = assert_raises(Basecamp::ApiError) { @account.projects.list.to_a }

    assert_equal 302, error.http_status
    assert_not_requested third
  end

  def test_walk_raises_on_a_first_page_redirect
    stub_request(:get, PROJECTS_URL).to_return(redirect_response)

    error = assert_raises(Basecamp::ApiError) { @account.projects.list.to_a }

    assert_equal 302, error.http_status
  end

  def test_page_read_raises_on_a_redirect
    stub_request(:get, PROJECTS_URL).to_return(redirect_response)

    error = assert_raises(Basecamp::ApiError) { @account.projects.list_page }

    assert_equal 302, error.http_status
    assert_equal "req-302", error.request_id
    assert_equal 7, error.retry_after
  end

  def test_walk_sends_a_positive_page
    stub = stub_request(:get, "#{PROJECTS_URL}?page=3").to_return(status: 200, body: projects(5).to_json, headers: json_headers)

    assert_equal [ 5 ], @account.projects.list(page: 3).map { |p| p["id"] }
    assert_requested stub, times: 1
  end

  def test_total_count_is_a_non_negative_decimal_or_nil
    {
      "75" => 75, " 12 " => 12, "0" => 0, nil => nil,
      "-3" => nil, "+3" => nil, "1_000" => nil, "abc" => nil, "12abc" => nil, "" => nil
    }.each do |header, expected|
      WebMock.reset!
      headers = header.nil? ? json_headers : json_headers("X-Total-Count" => header)
      stub_request(:get, PROJECTS_URL).to_return(status: 200, body: projects(1).to_json, headers: headers)

      actual = @account.projects.list_page.total_count
      expected.nil? ? assert_nil(actual, header.inspect) : assert_equal(expected, actual, header.inspect)
    end
  end

  def test_positive_page_selects_the_starting_page
    stub = stub_request(:get, "#{PROJECTS_URL}?page=3").to_return(
      status: 200, body: projects(7).to_json, headers: json_headers("Link" => "<#{PROJECTS_URL}?page=4>; rel=\"next\"")
    )

    page = @account.projects.list_page(page: 3)

    assert_requested stub, times: 1
    assert_equal "#{PROJECTS_URL}?page=4", page.next
  end

  def test_continuation_round_trips_through_its_string_form
    stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1).to_json, headers: json_headers("Link" => "<#{PROJECTS_URL}?page=2>; rel=\"next\"")
    )
    stub_request(:get, "#{PROJECTS_URL}?page=2").to_return(status: 200, body: projects(2).to_json, headers: json_headers)

    stored = JSON.parse({ "next" => @account.projects.list_page.next }.to_json)["next"]
    page = @account.projects.list_page(continuation: stored)

    assert_equal [ 2 ], page.items.map { |p| p["id"] }
  end

  def test_empty_continuation_reads_the_first_page
    stub = stub_request(:get, PROJECTS_URL).to_return(status: 200, body: projects(1).to_json, headers: json_headers)

    @account.projects.list_page(continuation: "")

    assert_requested stub, times: 1
  end

  def test_cross_origin_next_link_is_refused
    stub = stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1).to_json,
      headers: json_headers("Link" => "<https://evil.example.com/12345/projects.json?page=2>; rel=\"next\"")
    )

    error = assert_raises(Basecamp::ApiError) { @account.projects.list_page }
    assert_match(/different origin/, error.message)
    assert_requested stub, times: 1
  end

  def test_downgraded_next_link_is_refused
    stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1).to_json,
      headers: json_headers("Link" => "<http://3.basecampapi.com/12345/projects.json?page=2>; rel=\"next\"")
    )

    assert_raises(Basecamp::ApiError) { @account.projects.list_page }
  end

  def test_cross_origin_continuation_is_refused_before_any_request
    stub_request(:any, /.*/)

    [
      "https://evil.example.com/12345/projects.json?page=2",
      "http://3.basecampapi.com/12345/projects.json?page=2",
      "https://3.basecampapi.com:8443/12345/projects.json?page=2"
    ].each do |continuation|
      error = assert_raises(Basecamp::UsageError) { @account.projects.list_page(continuation: continuation) }
      assert_equal "usage", error.code, continuation
    end

    assert_not_requested :any, /.*/
  end

  # The transport's own credential guard lets localhost through, so only the
  # continuation's same-origin check refuses this one.
  def test_localhost_continuation_off_the_configured_origin_is_refused_before_any_request
    continuation = "http://localhost/12345/projects.json?page=2"
    stub = stub_request(:get, continuation).to_return(status: 200, body: projects(2).to_json, headers: json_headers)

    error = assert_raises(Basecamp::UsageError) { @account.projects.list_page(continuation: continuation) }
    assert_equal "usage", error.code
    assert_not_requested stub
  end

  def test_relative_or_malformed_continuation_is_refused_before_any_request
    stub_request(:any, /.*/)

    [ "/12345/projects.json?page=2", "projects.json?page=2", "mailto:someone", "https://", "http://[bad", 42 ].each do |continuation|
      error = assert_raises(Basecamp::UsageError) { @account.projects.list_page(continuation: continuation) }
      assert_equal "usage", error.code, continuation.inspect
    end

    assert_not_requested :any, /.*/
  end

  def test_default_port_continuation_is_same_origin
    continuation = "https://3.basecampapi.com:443/12345/projects.json?page=2"
    stub = stub_request(:get, "#{PROJECTS_URL}?page=2").to_return(status: 200, body: projects(2).to_json, headers: json_headers)

    @account.projects.list_page(continuation: continuation)

    assert_requested stub, times: 1
  end

  def test_errors_map_as_the_walk_maps_them
    stub_request(:get, PROJECTS_URL).to_return(status: 404, body: "{}", headers: json_headers)

    assert_raises(Basecamp::NotFoundError) { @account.projects.list_page }
  end

  def test_operation_hooks_name_the_walking_operation
    hooks = RecordingHooks.new
    account = create_account_client(account_id: "12345", hooks: hooks)
    stub_request(:get, PROJECTS_URL).to_return(status: 200, body: projects(1).to_json, headers: json_headers)

    account.projects.list_page

    assert_equal [ [ "projects", "list" ] ], hooks.started
    assert_equal 1, hooks.ended
  end

  def test_page_reads_fire_request_hooks_but_never_the_pagination_hook
    hooks = RecordingHooks.new
    account = create_account_client(account_id: "12345", hooks: hooks)
    stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1).to_json, headers: json_headers("Link" => "<#{PROJECTS_URL}?page=2>; rel=\"next\"")
    )
    stub_request(:get, "#{PROJECTS_URL}?page=2").to_return(status: 200, body: projects(2).to_json, headers: json_headers)

    account.projects.list_page(continuation: account.projects.list_page.next)

    assert_equal [], hooks.paginated
    assert_equal 2, hooks.requests
    assert_equal [ [ "projects", "list" ] ] * 2, hooks.started
  end

  def test_the_walk_still_fires_the_pagination_hook
    hooks = RecordingHooks.new
    account = create_account_client(account_id: "12345", hooks: hooks)
    stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1).to_json, headers: json_headers("Link" => "<#{PROJECTS_URL}?page=2>; rel=\"next\"")
    )
    stub_request(:get, "#{PROJECTS_URL}?page=2").to_return(status: 200, body: projects(2).to_json, headers: json_headers)

    account.projects.list.to_a

    assert_equal [ 1, 2 ], hooks.paginated
  end

  def test_an_empty_page_with_a_next_is_truthy_and_its_items_are_frozen
    items = []
    page = Basecamp::Page.new(items: items, next_continuation: "#{PROJECTS_URL}?page=2", total_count: nil)

    assert page, "a Page with no items is still truthy"
    assert page.has_next?
    assert_predicate page.items, :frozen?
    assert_raises(FrozenError) { page.items << { "id" => 1 } }
    items << { "id" => 1 }
    assert_equal 0, page.size, "the Page holds a copy, not the caller's array"
  end

  def test_page_is_enumerable_over_its_items
    page = Basecamp::Page.new(items: [ { "id" => 1 }, { "id" => 2 } ], next_continuation: nil, total_count: 0)

    assert_equal [ 1, 2 ], page.map { |p| p["id"] }
    assert_equal 2, page.size
    assert_equal 2, page.each.size
    assert_equal 0, page.total_count
    assert_predicate page, :frozen?
  end

  # -- reports.person_progress_page (wrapped) ----------------------------------

  def progress_body(*ids)
    { "person" => { "id" => 456, "name" => "Jane Doe" }, "events" => ids.map { |id| { "id" => id } } }
  end

  def test_wrapped_first_page_returns_the_wrapper_with_one_page
    stub = stub_request(:get, PROGRESS_URL).to_return(
      status: 200, body: progress_body(1, 2).to_json,
      headers: json_headers("Link" => "</12345/reports/users/progress/456.json?page=2>; rel=\"next\"", "X-Total-Count" => "3")
    )
    stub_request(:get, "#{PROGRESS_URL}?page=2").to_return(status: 200, body: progress_body(3).to_json, headers: json_headers)

    result = @account.reports.person_progress_page(person_id: 456)

    assert_equal "Jane Doe", result["person"]["name"]
    assert_equal 456, result["person"]["id"]
    page = result["events"]
    assert_kind_of Basecamp::Page, page
    assert_equal [ 1, 2 ], page.map { |e| e["id"] }
    assert_equal "#{PROGRESS_URL}?page=2", page.next
    assert_equal 3, page.total_count
    assert_requested stub, times: 1
    assert_not_requested :get, "#{PROGRESS_URL}?page=2"
  end

  def test_wrapped_last_page_via_continuation
    stub_request(:get, PROGRESS_URL).to_return(status: 500)
    followed = stub_request(:get, "#{PROGRESS_URL}?page=2").to_return(
      status: 200, body: { "person" => { "id" => "456", "name" => "Jane Doe" }, "events" => [ { "id" => 3 } ] }.to_json,
      headers: json_headers
    )

    result = @account.reports.person_progress_page(person_id: 456, continuation: "#{PROGRESS_URL}?page=2")

    assert_requested followed, times: 1
    assert_equal 456, result["person"]["id"], "the continued page's wrapper is decoded too"
    assert_equal [ 3 ], result["events"].map { |e| e["id"] }
    assert_nil result["events"].next
    assert_nil result["events"].total_count
    assert_not result["events"].has_next?
  end

  def test_wrapped_cross_origin_next_link_is_refused
    stub_request(:get, PROGRESS_URL).to_return(
      status: 200, body: progress_body(1).to_json,
      headers: json_headers("Link" => "<https://evil.example.com/12345/reports/users/progress/456.json?page=2>; rel=\"next\"")
    )

    assert_raises(Basecamp::ApiError) { @account.reports.person_progress_page(person_id: 456) }
  end

  def test_wrapped_cross_origin_continuation_is_refused_before_any_request
    stub_request(:any, /.*/)

    error = assert_raises(Basecamp::UsageError) do
      @account.reports.person_progress_page(person_id: 456, continuation: "https://evil.example.com/x.json")
    end
    assert_equal "usage", error.code
    assert_raises(Basecamp::UsageError) do
      @account.reports.person_progress_page(person_id: 456, continuation: "/12345/reports/users/progress/456.json?page=2")
    end
    assert_not_requested :any, /.*/
  end

  # -- the walk is unchanged and agrees with the page reads ---------------------

  def test_walk_and_page_reads_visit_the_same_pages
    stub_request(:get, PROJECTS_URL).to_return(
      status: 200, body: projects(1, 2).to_json, headers: json_headers("Link" => "<projects.json?page=2>; rel=\"next\"")
    )
    stub_request(:get, "#{PROJECTS_URL}?page=2").to_return(
      status: 200, body: projects(3).to_json, headers: json_headers("Link" => "</12345/projects.json?page=3>; rel=\"next\"")
    )
    stub_request(:get, "#{PROJECTS_URL}?page=3").to_return(status: 200, body: projects(4).to_json, headers: json_headers)

    walked = @account.projects.list.map { |p| p["id"] }

    read = []
    continuation = nil
    loop do
      page = @account.projects.list_page(continuation: continuation)
      read.concat(page.map { |p| p["id"] })
      continuation = page.next
      break unless page.has_next?
    end

    assert_equal [ 1, 2, 3, 4 ], walked
    assert_equal walked, read
  end

  class RecordingHooks < Basecamp::NoopHooks
    attr_reader :started, :ended, :paginated, :requests

    def initialize
      super
      @started = []
      @ended = 0
      @paginated = []
      @requests = 0
    end

    def on_paginate(_url, page)
      @paginated << page
    end

    def on_request_start(_info)
      @requests += 1
    end

    def on_operation_start(info)
      @started << [ info.service, info.operation ]
    end

    def on_operation_end(_info, _result)
      @ended += 1
    end
  end
end
