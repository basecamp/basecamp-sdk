# frozen_string_literal: true

require "test_helper"
require "faraday"

# SPEC §13 "Per-Call Request Options": the options a caller attaches to one call
# reach the transport on every request that call makes, and only caller headers
# ever reach the wire.
class RequestOptionsTest < Minitest::Test
  include TestHelper

  # Refreshes once per call, for the 401 replay cases.
  class RefreshingProvider
    include Basecamp::TokenProvider

    attr_reader :refresh_count

    def initialize
      @refresh_count = 0
    end

    def access_token
      "token-#{@refresh_count}"
    end

    def refreshable?
      true
    end

    def refresh
      @refresh_count += 1
      true
    end
  end

  # Stands in for an app's own Faraday adapter: records the options each
  # request carried in its context, then sends it as Net::HTTP would (so
  # WebMock still answers it).
  class RecordingAdapter < Faraday::Adapter::NetHttp
    class << self
      attr_accessor :seen
    end

    def call(env)
      self.class.seen << env.request.context&.[](Basecamp::RequestOptions::CONTEXT_KEY)
      super
    end
  end

  # A key the app owns, as the SPEC asks: nothing else can collide with it.
  CACHE_POLICY = Object.new.freeze
  SECRET_VALUE = "value-that-must-never-reach-the-wire"
  JSON_HEADERS = { "Content-Type" => "application/json" }.freeze
  PROJECT = { "id" => 1, "name" => "P" }.freeze

  # The app's transport, installed through the client's Faraday seam.
  SEAM = ->(conn) { conn.adapter RecordingAdapter }

  def setup
    RecordingAdapter.seen = []
    @config = Basecamp::Config.new(base_url: TestHelpers::BASE_URL, max_retries: 3, base_delay: 0.001, max_jitter: 0.0)
    @http = Basecamp::Http.new(config: @config, token_provider: test_token_provider, faraday: SEAM)
  end

  def account_client
    Basecamp::Client.new(config: @config, token_provider: test_token_provider, faraday: SEAM).for_account("1")
  end

  def options(**kwargs)
    Basecamp::RequestOptions.new(values: { CACHE_POLICY => SECRET_VALUE }, headers: { "X-Request-Tag" => "tag" }, **kwargs)
  end

  def url(path)
    "https://3.basecampapi.com#{path}"
  end

  def assert_every_request_carries(opts, count)
    assert_equal count, RecordingAdapter.seen.size
    RecordingAdapter.seen.each { |seen| assert_same opts, seen }
    assert_requested(:any, %r{\Ahttps://3\.basecampapi\.com/}, headers: { "X-Request-Tag" => "tag" }, times: count)
  end

  def test_every_retry_attempt_carries_the_options
    stub_request(:get, url("/a.json")).to_return({ status: 503 }, { status: 200, body: "{}", headers: JSON_HEADERS })
    opts = options

    @http.get("/a.json", request_options: opts)

    assert_every_request_carries(opts, 2)
  end

  def test_a_network_error_retry_carries_the_options
    stub_request(:get, url("/a.json")).to_raise(Errno::ECONNREFUSED).then
      .to_return(status: 200, body: "{}", headers: JSON_HEADERS)
    opts = options

    @http.get("/a.json", request_options: opts)

    assert_every_request_carries(opts, 2)
  end

  def test_every_page_of_a_walk_carries_the_options
    stub_request(:get, url("/p.json"))
      .to_return(status: 200, body: [ PROJECT ].to_json, headers: JSON_HEADERS.merge("Link" => '<https://3.basecampapi.com/p.json?page=2>; rel="next"'))
    stub_request(:get, url("/p.json?page=2")).to_return(status: 200, body: [ PROJECT ].to_json, headers: JSON_HEADERS)
    opts = options

    assert_equal 2, @http.paginate("/p.json", request_options: opts).to_a.size

    assert_every_request_carries(opts, 2)
  end

  def test_a_re_enumeration_refetch_carries_the_options
    stub_request(:get, url("/p.json")).to_return(status: 200, body: [ PROJECT ].to_json, headers: JSON_HEADERS)
    opts = options
    enum = @http.paginate("/p.json", request_options: opts)

    2.times { enum.to_a }

    assert_every_request_carries(opts, 2)
  end

  def test_the_get_refresh_replay_carries_the_options
    provider = RefreshingProvider.new
    http = Basecamp::Http.new(config: @config, token_provider: provider, faraday: SEAM)
    stub_request(:get, url("/a.json")).to_return({ status: 401 }, { status: 200, body: "{}", headers: JSON_HEADERS })
    opts = options

    http.get("/a.json", request_options: opts)

    assert_equal 1, provider.refresh_count
    assert_every_request_carries(opts, 2)
  end

  def test_the_mutation_refresh_replay_carries_the_options
    provider = RefreshingProvider.new
    http = Basecamp::Http.new(config: @config, token_provider: provider, faraday: SEAM)
    stub_request(:post, url("/a.json")).to_return({ status: 401 }, { status: 201, body: "{}", headers: JSON_HEADERS })
    opts = options

    http.post("/a.json", body: { "x" => 1 }, request_options: opts)

    assert_equal 1, provider.refresh_count
    assert_every_request_carries(opts, 2)
  end

  def test_configure_runs_on_every_attempt_after_the_sdk_headers
    seen = []
    opts = options(configure: lambda { |req|
      seen << req.headers.to_h.slice("Authorization", "User-Agent", "Accept", "Content-Type", "X-Request-Tag")
      req.headers["X-Configured"] = "yes"
    })
    stub_request(:post, url("/a.json")).to_return(status: 201, body: "{}", headers: JSON_HEADERS)
    stub_request(:get, url("/b.json")).to_return({ status: 503 }, { status: 200, body: "{}", headers: JSON_HEADERS })

    @http.post("/a.json", body: { "x" => 1 }, request_options: opts)
    @http.get("/b.json", request_options: opts)

    assert_equal 3, seen.size
    assert_equal "Bearer #{TestHelpers::ACCESS_TOKEN}", seen.first["Authorization"]
    assert_equal Basecamp::Http::USER_AGENT, seen.first["User-Agent"]
    assert_equal "application/json", seen.first["Content-Type"]
    assert_equal "tag", seen.first["X-Request-Tag"]
    assert_requested(:post, url("/a.json"), headers: { "X-Configured" => "yes", "Content-Type" => "application/json" },
      body: '{"x":1}')
    assert_requested(:get, url("/b.json"), headers: { "X-Configured" => "yes" }, times: 2)
  end

  def test_configure_can_change_an_owned_header
    opts = Basecamp::RequestOptions.new(configure: ->(req) { req.headers["Accept"] = "application/vnd.test" })
    stub_request(:get, url("/a.json")).to_return(status: 200, body: "{}", headers: JSON_HEADERS)

    @http.get("/a.json", request_options: opts)

    assert_requested(:get, url("/a.json"), headers: { "Accept" => "application/vnd.test" })
  end

  def test_a_caller_header_replaces_a_same_named_header_in_any_case
    opts = Basecamp::RequestOptions.new(headers: { "x-request-tag" => "lower" })
    stub_request(:get, url("/a.json")).to_return(status: 200, body: "{}", headers: JSON_HEADERS)

    @http.get("/a.json", request_options: opts)

    assert_requested(:get, url("/a.json"), headers: { "X-Request-Tag" => "lower" })
  end

  def test_owned_headers_are_refused_case_insensitively_before_any_request
    stub_request(:any, %r{\Ahttps://3\.basecampapi\.com/})

    %w[Authorization authorization USER-AGENT Accept content-type].each do |name|
      error = assert_raises(Basecamp::UsageError) { Basecamp::RequestOptions.new(headers: { name => "x" }) }
      assert_equal "usage", error.code
    end

    assert_not_requested(:any, %r{\Ahttps://3\.basecampapi\.com/})
  end

  def test_transport_headers_are_refused_before_any_request
    stub_request(:any, %r{\Ahttps://3\.basecampapi\.com/})

    %w[Host content-length Transfer-Encoding connection Keep-Alive upgrade Expect te Trailer].each do |name|
      error = assert_raises(Basecamp::UsageError) { Basecamp::RequestOptions.new(headers: { name => "x" }) }
      assert_equal "usage", error.code
    end

    assert_not_requested(:any, %r{\Ahttps://3\.basecampapi\.com/})
  end

  def test_unsafe_header_names_and_values_are_refused
    [ { "X-Tag" => "a\r\nX-Injected: 1" }, { "X-Tag" => "a\nb" }, { "X-Tag" => "a\0b" },
      { "Bad Name" => "v" }, { "Bad:Name" => "v" }, { "" => "v" }, { "X-Tag" => 1 },
      { "X-Tag" => (+"a\r\n\xFF").force_encoding("UTF-8") }, { (+"X\xFF").force_encoding("UTF-8") => "v" } ].each do |headers|
      assert_raises(Basecamp::UsageError, headers.inspect) { Basecamp::RequestOptions.new(headers: headers) }
    end
  end

  def test_a_value_that_is_not_request_options_is_a_usage_error_before_any_request
    stub_request(:any, %r{\Ahttps://3\.basecampapi\.com/})
    account = account_client

    error = assert_raises(Basecamp::UsageError) { account.projects.list(request_options: { headers: {} }) }

    assert_equal "usage", error.code
    assert_not_requested(:any, %r{\Ahttps://3\.basecampapi\.com/})
  end

  def test_empty_options_change_nothing
    stub_request(:post, url("/a.json")).to_return(status: 201, body: "{}", headers: JSON_HEADERS)
    captured = []
    WebMock.after_request { |req, _| captured << [ req.headers, req.body, req.uri.to_s ] }

    @http.post("/a.json", body: { "x" => 1 })
    @http.post("/a.json", body: { "x" => 1 }, request_options: Basecamp::RequestOptions.new)

    assert_equal [ nil, nil ], RecordingAdapter.seen
    assert_equal captured[0], captured[1]
  ensure
    WebMock::CallbackRegistry.reset
  end

  def test_values_never_reach_the_wire_and_do_not_persist
    stub_request(:post, url("/a.json")).to_return(status: 201, body: "{}", headers: JSON_HEADERS)
    wire = []
    WebMock.after_request { |req, _| wire << [ req.headers.to_a.flatten, req.body, req.uri.to_s ].flatten.join("\n") }

    @http.post("/a.json", body: { "x" => 1 }, request_options: options)
    @http.post("/a.json", body: { "x" => 1 })

    wire.each { |text| assert_not_includes text, SECRET_VALUE }
    assert_includes wire[0], "tag"
    assert_not_includes wire[1], "X-Request-Tag"
    assert_nil RecordingAdapter.seen[1]
  ensure
    WebMock::CallbackRegistry.reset
  end

  def test_generated_operations_carry_the_options_through_every_page
    account = account_client
    stub_request(:get, url("/1/projects.json"))
      .to_return(status: 200, body: [ PROJECT ].to_json,
        headers: JSON_HEADERS.merge("Link" => '<https://3.basecampapi.com/1/projects.json?page=2>; rel="next"'))
    stub_request(:get, url("/1/projects.json?page=2")).to_return(status: 200, body: [ PROJECT ].to_json, headers: JSON_HEADERS)
    stub_request(:delete, url("/1/projects/7.json")).to_return(status: 204)
    opts = options

    account.projects.list(request_options: opts).to_a
    account.projects.trash(project_id: 7, request_options: opts)

    assert_every_request_carries(opts, 3)
  end

  def test_wrapped_pages_raw_uploads_and_json_puts_carry_the_options
    account = account_client
    stub_request(:get, url("/1/reports/users/progress/5.json"))
      .to_return(status: 200, body: { "person" => {}, "events" => [ { "id" => 1 } ] }.to_json,
        headers: JSON_HEADERS.merge("Link" => '<https://3.basecampapi.com/1/reports/users/progress/5.json?page=2>; rel="next"'))
    stub_request(:get, url("/1/reports/users/progress/5.json?page=2"))
      .to_return(status: 200, body: { "events" => [ { "id" => 2 } ] }.to_json, headers: JSON_HEADERS)
    stub_request(:post, url("/1/attachments.json?name=a.txt")).to_return(status: 201, body: "{}", headers: JSON_HEADERS)
    stub_request(:put, url("/1/comments/9.json")).to_return(status: 200, body: "{}", headers: JSON_HEADERS)
    opts = options

    assert_equal 2, account.reports.person_progress(person_id: 5, request_options: opts)["events"].to_a.size
    account.attachments.create(data: "hi", content_type: "text/plain", name: "a.txt", request_options: opts)
    account.comments.update(comment_id: 9, content: "c", request_options: opts)

    assert_every_request_carries(opts, 4)
    assert_requested(:post, url("/1/attachments.json?name=a.txt"), headers: { "Content-Type" => "text/plain" })
  end

  def test_paginate_key_carries_the_options
    stub_request(:get, url("/k.json")).to_return(status: 200, body: { "items" => [ 1 ] }.to_json, headers: JSON_HEADERS)
    opts = options

    @http.paginate_key("/k.json", key: "items", request_options: opts).to_a

    assert_every_request_carries(opts, 1)
  end

  def test_multipart_uploads_carry_the_options
    account = account_client
    stub_request(:put, url("/1/projects/7/logo.json")).to_return(status: 204)
    opts = options

    account.projects.update_project_logo(project_id: 7, io: "png", filename: "a.png", content_type: "image/png",
      request_options: opts)

    assert_every_request_carries(opts, 1)
  end

  # An app middleware installed through the seam reads the values on every
  # retry attempt and every page, with the stock adapter left in place.
  class CachePolicyMiddleware < Faraday::Middleware
    class << self
      attr_accessor :policies
    end

    def on_request(env)
      options = env.request.context&.[](Basecamp::RequestOptions::CONTEXT_KEY)
      self.class.policies << [ env.url.to_s, options&.values&.[](CACHE_POLICY), env.request_headers["Authorization"] ]
    end
  end

  def test_a_middleware_installed_through_the_seam_reads_values_on_each_retry_and_page
    CachePolicyMiddleware.policies = []
    account = Basecamp::Client.new(config: @config, token_provider: test_token_provider,
      faraday: ->(conn) { conn.use CachePolicyMiddleware }).for_account("1")
    stub_request(:get, url("/1/projects.json"))
      .to_return({ status: 503 },
        { status: 200, body: [ PROJECT ].to_json,
          headers: JSON_HEADERS.merge("Link" => '<https://3.basecampapi.com/1/projects.json?page=2>; rel="next"') })
    stub_request(:get, url("/1/projects.json?page=2")).to_return(status: 200, body: [ PROJECT ].to_json, headers: JSON_HEADERS)
    opts = Basecamp::RequestOptions.new(values: { CACHE_POLICY => :cache_then_network })

    account.projects.list(request_options: opts).to_a
    account.projects.list(max_items: 1).first

    seen = CachePolicyMiddleware.policies
    assert_equal 4, seen.size
    assert_equal [ :cache_then_network ] * 3, seen.first(3).map { |_, policy, _| policy }
    assert_equal url("/1/projects.json?page=2"), seen[2][0]
    assert_nil seen[3][1]
    seen.each { |_, _, auth| assert_equal "Bearer #{TestHelpers::ACCESS_TOKEN}", auth }
    assert_equal [], RecordingAdapter.seen
  end

  def test_the_seam_must_be_callable
    assert_raises(ArgumentError) do
      Basecamp::Client.new(config: @config, token_provider: test_token_provider, faraday: :nope)
    end
  end

  def test_header_names_differing_only_by_case_are_refused_before_any_request
    stub_request(:any, %r{\Ahttps://3\.basecampapi\.com/})

    [ { "X-Trace" => "a", "x-trace" => "b" }, { "X-Trace" => "a", :"X-TRACE" => "b" },
      { "X-Trace" => "a", :"X-Trace" => "b" } ].each do |headers|
      error = assert_raises(Basecamp::UsageError, headers.inspect) { Basecamp::RequestOptions.new(headers: headers) }
      assert_equal "usage", error.code
    end
    assert_equal({ "X-Trace" => "a", "X-Other" => "b" }, \
      Basecamp::RequestOptions.new(headers: { "X-Trace" => "a", "X-Other" => "b" }).headers)

    assert_not_requested(:any, %r{\Ahttps://3\.basecampapi\.com/})
  end

  def test_configure_that_changes_the_method_is_refused_and_nothing_is_sent
    stub_request(:any, /.*/)
    opts = Basecamp::RequestOptions.new(configure: ->(req) { req.http_method = :delete })

    error = assert_raises(Basecamp::UsageError) { @http.get("/a.json", request_options: opts) }

    assert_equal "usage", error.code
    assert_match(/method/, error.message)
    assert_empty RecordingAdapter.seen
    assert_not_requested(:any, /.*/)
  end

  def test_configure_that_moves_the_request_to_another_origin_is_refused_and_nothing_is_sent
    stub_request(:any, /.*/)

    [ "https://evil.example/a.json", "http://3.basecampapi.com/a.json", "https://3.basecampapi.com:8443/a.json" ].each do |target|
      calls = 0
      opts = Basecamp::RequestOptions.new(configure: lambda { |req|
        calls += 1
        req.path = target
      })
      error = assert_raises(Basecamp::UsageError, target) { @http.get("/a.json", request_options: opts) }
      assert_equal "usage", error.code
      assert_equal 1, calls, "refused on the first attempt, not retried: #{target}"
    end

    assert_empty RecordingAdapter.seen
    assert_not_requested(:any, /.*/)
  end

  def test_configure_may_change_the_path_within_the_origin
    stub_request(:get, url("/b.json")).to_return(status: 200, body: "{}", headers: JSON_HEADERS)
    stub_request(:get, url("/c.json")).to_return(status: 200, body: "{}", headers: JSON_HEADERS)

    stub_request(:get, url("///evil.example/a.json")).to_return(status: 200, body: "{}", headers: JSON_HEADERS)

    # The origin is judged as Faraday resolves the path against the
    # connection's url_prefix: a scheme-relative path stays on the API origin.
    [ "/b.json", "c.json", "https://3.basecampapi.com/b.json", "https://3.basecampapi.com:443/c.json",
      "//evil.example/a.json" ].each do |target|
      @http.get("/a.json", request_options: Basecamp::RequestOptions.new(configure: ->(req) { req.path = target }))
    end

    assert_requested(:get, url("/b.json"), times: 2)
    assert_requested(:get, url("/c.json"), times: 2)
    assert_requested(:get, url("///evil.example/a.json"))
  end

  def test_the_basecamp_client_factory_reaches_the_faraday_seam
    stub_request(:get, url("/1/projects.json")).to_return(status: 200, body: [ PROJECT ].to_json, headers: JSON_HEADERS)
    opts = options

    [ Basecamp.client(access_token: "t", account_id: "1", faraday: SEAM),
      Basecamp.client(auth: Basecamp::BearerAuth.new(test_token_provider), account_id: "1", faraday: SEAM) \
    ].each { |account| account.projects.list(request_options: opts).to_a }

    assert_every_request_carries(opts, 2)
  end
end
