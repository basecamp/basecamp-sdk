# frozen_string_literal: true

require "test_helper"
require "faraday"
require "net/http"
require "stringio"
require "tempfile"

# SPEC §13 "Request Executor": an app executor sends each request once, as
# given, with no auth, retry, cache or redirect policy of the SDK's; the
# default executor is today's stack.
class ExecutorTest < Minitest::Test
  include TestHelper

  # Answers each request from a block (default: 200 "{}") and records it.
  class FakeExecutor
    attr_reader :requests

    def initialize(&responder)
      @responder = responder || ->(_request) { Basecamp::ExecutorResponse.new(status: 200, body: "{}") }
      @requests = []
    end

    def call(request)
      @requests << request
      @responder.call(request)
    end
  end

  # Refreshes on every 401, counting each call.
  class RefreshableProvider
    include Basecamp::TokenProvider

    attr_reader :calls

    def initialize
      @calls = 0
    end

    def access_token
      @calls += 1
      "token"
    end

    def refreshable?
      true
    end

    def refresh
      @calls += 1
      true
    end
  end

  # Readable and nothing more, so no layer can learn its length in advance.
  class SizelessReader
    def initialize(data)
      @io = StringIO.new(data)
    end

    def read(length = nil, buffer = nil)
      @io.read(length, buffer)
    end
  end

  class RecordingHooks
    include Basecamp::Hooks

    attr_reader :events

    def initialize
      @events = []
    end

    def on_request_start(info)
      @events << [ :start, info.method, info.attempt ]
    end

    def on_request_end(info, result)
      @events << [ :end, info.attempt, result.status_code, result.error&.code ]
    end

    def on_retry(info, attempt, error, delay)
      @events << [ :retry, attempt ]
    end
  end

  # A signed global id naming Person id, as BC3 mints one (the signature is
  # not checked client-side).
  def person_sgid(id)
    gid = "gid://bc3/Person/#{id}".b
    marshal = ->(value) { "I\"" + (value.bytesize + 5).chr + value + "\x06:\x06ET" }
    payload = "\x04\x08{\aI\"\bgid\x06:\x06ET" + marshal.call(gid) + "I\"\fpurpose\x06;\x00T" + marshal.call("attachable")
    "#{[ payload.b ].pack("m0").tr("+/", "-_").delete("=")}--abc123"
  end

  def reply(status, body = "{}", headers = {})
    Basecamp::ExecutorResponse.new(status: status, headers: headers, body: body)
  end

  def account_on(executor, hooks: nil, token_provider: nil)
    Basecamp::Client.new(config: config, executor: executor, hooks: hooks, token_provider: token_provider) \
      .for_account(ACCOUNT_ID)
  end

  # --- construction ----------------------------------------------------------

  def test_construction_needs_no_token
    executor = FakeExecutor.new
    account_on(executor).projects.get(project_id: 1)

    assert_equal 1, executor.requests.size
    assert_nil executor.requests.first.header("Authorization")
  end

  def test_basecamp_client_accepts_an_executor_without_a_token
    executor = FakeExecutor.new
    Basecamp.client(executor: executor, account_id: ACCOUNT_ID).projects.get(project_id: 1)

    assert_equal 1, executor.requests.size
  end

  def test_executor_with_faraday_is_refused
    error = assert_raises(Basecamp::UsageError) do
      Basecamp::Client.new(config: config, executor: FakeExecutor.new, faraday: Faraday.new)
    end
    assert_match(/faraday/, error.message)
  end

  def test_executor_must_respond_to_call
    assert_raises(Basecamp::UsageError) { Basecamp::Client.new(config: config, executor: Object.new) }
  end

  def test_configure_is_refused_before_execute
    executor = FakeExecutor.new
    options = Basecamp::RequestOptions.new(configure: ->(_req) { })

    assert_raises(Basecamp::UsageError) do
      account_on(executor).projects.get(project_id: 1, request_options: options)
    end
    assert_empty executor.requests
  end

  # --- the request ---------------------------------------------------------

  def test_request_carries_operation_url_headers_and_options
    executor = FakeExecutor.new
    options = Basecamp::RequestOptions.new(headers: { "X-Trace" => "abc" })
    account_on(executor).projects.get(project_id: 42, request_options: options)

    request = executor.requests.first
    assert_equal "GET", request.method
    assert_equal "#{BASE_URL}/#{ACCOUNT_ID}/projects/42.json", request.url
    assert_equal "GetProject", request.operation_id
    assert_equal "projects", request.operation.service
    assert_equal "get", request.operation.operation
    assert request.idempotent?
    assert_equal "abc", request.header("x-trace")
    assert_equal "application/json", request.header("Accept")
    assert_same options, request.request_options
  end

  def test_json_body_is_bytes_and_post_is_not_idempotent
    executor = FakeExecutor.new { reply(201) }
    account_on(executor).todos.create(todolist_id: 7, content: "Hi")

    request = executor.requests.first
    assert_equal "POST", request.method
    assert_not request.idempotent?
    assert request.body.bytes?
    assert_equal({ "content" => "Hi" }, JSON.parse(request.body.data))
    assert_equal "application/json", request.header("Content-Type")
  end

  def test_query_parameters_are_in_the_url
    executor = FakeExecutor.new { reply(200, "[]") }
    account_on(executor).projects.list(status: "archived").to_a

    assert_equal "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?status=archived", executor.requests.first.url
  end

  # --- one execute per call, whatever the status ---------------------------

  def test_a_503_get_is_executed_once
    executor = FakeExecutor.new { reply(503, '{"error":"down"}') }
    error = assert_raises(Basecamp::ApiError) { account_on(executor).projects.get(project_id: 1) }

    assert_equal 503, error.http_status
    assert_equal 1, executor.requests.size
  end

  def test_a_401_is_executed_once_and_the_provider_is_never_called
    provider = RefreshableProvider.new
    executor = FakeExecutor.new { reply(401) }
    error = assert_raises(Basecamp::AuthError) do
      account_on(executor, token_provider: provider).projects.get(project_id: 1)
    end

    assert_equal Basecamp::ErrorCode::AUTH, error.code
    assert_equal 1, executor.requests.size
    assert_equal 0, provider.calls
  end

  def test_a_raised_error_is_executed_once_and_reaches_the_caller_unchanged
    boom = IOError.new("socket closed")
    executor = FakeExecutor.new { raise boom }
    error = assert_raises(IOError) { account_on(executor).projects.get(project_id: 1) }

    assert_equal 1, executor.requests.size
    assert_same boom, error
  end

  def test_a_put_answered_503_is_executed_once
    executor = FakeExecutor.new { reply(503) }
    assert_raises(Basecamp::ApiError) do
      account_on(executor).projects.update(project_id: 1, name: "Renamed")
    end

    assert_equal 1, executor.requests.size
    assert_equal "PUT", executor.requests.first.method
  end

  def test_a_429_is_executed_once_and_keeps_retry_after
    executor = FakeExecutor.new { reply(429, "{}", { "Retry-After" => "7" }) }
    error = assert_raises(Basecamp::RateLimitError) { account_on(executor).projects.get(project_id: 1) }

    assert_equal 7, error.retry_after
    assert_equal 1, executor.requests.size
  end

  # --- executor outcomes ---------------------------------------------------

  def test_cache_miss_maps_to_cache_miss
    executor = FakeExecutor.new { raise Basecamp::Executor::CacheMiss }
    error = assert_raises(Basecamp::CacheMissError) { account_on(executor).projects.get(project_id: 1) }

    assert_equal Basecamp::ErrorCode::CACHE_MISS, error.code
    assert_equal Basecamp::ExitCode::CACHE_MISS, error.exit_code
    assert_not error.retryable?
  end

  def test_a_504_answering_only_if_cached_is_cache_miss
    executor = FakeExecutor.new { reply(504) }
    options = Basecamp::RequestOptions.new(headers: { "Cache-Control" => "only-if-cached" })
    error = assert_raises(Basecamp::CacheMissError) do
      account_on(executor).projects.get(project_id: 1, request_options: options)
    end

    assert_equal 504, error.http_status
    assert_equal 1, executor.requests.size
  end

  def test_a_504_without_only_if_cached_is_an_api_error
    executor = FakeExecutor.new { reply(504) }
    error = assert_raises(Basecamp::ApiError) { account_on(executor).projects.get(project_id: 1) }

    assert error.retryable?
  end

  def test_timeout_maps_to_a_retryable_network_error
    executor = FakeExecutor.new { raise Basecamp::Executor::Timeout }
    error = assert_raises(Basecamp::NetworkError) { account_on(executor).projects.get(project_id: 1) }

    assert error.retryable?
    assert_kind_of Basecamp::Executor::Timeout, error.cause
  end

  def test_rubys_own_timeouts_read_as_timeout
    [ ::Timeout::Error.new("execution expired"), Net::OpenTimeout.new, Net::ReadTimeout.new ].each do |thrown|
      executor = FakeExecutor.new { raise thrown }
      error = assert_raises(Basecamp::NetworkError) { account_on(executor).projects.get(project_id: 1) }

      assert error.retryable?
      assert_same thrown, error.cause
    end
  end

  def test_a_timeout_on_a_downloads_hop_1_is_the_fixed_network_error
    executor = FakeExecutor.new { raise Net::ReadTimeout.new("https://storage.example/x?signature=secret") }
    error = assert_raises(Basecamp::NetworkError) do
      account_on(executor).download_url("https://3.basecampapi.com/999/blobs/a/download/f.png")
    end

    assert_equal "Request timed out", error.message
    assert_nil error.cause
  end

  def test_cancellation_propagates_unwrapped
    executor = FakeExecutor.new { sleep 5 }

    assert_raises(Timeout::Error) do
      Timeout.timeout(0.1) { account_on(executor).projects.get(project_id: 1) }
    end
  end

  def test_an_invalid_reply_is_a_usage_error
    executor = FakeExecutor.new { :not_a_response }
    assert_raises(Basecamp::UsageError) { account_on(executor).projects.get(project_id: 1) }
  end

  # --- SPEC §13: the executor's own errors are the app's ---------------------

  # An app's own error type. retry_after is defined, and raises, so a hook
  # result that duck-reads it off any error fails the test.
  class AppNetworkError < StandardError
    def retry_after
      raise "the SDK read retry_after off an app executor's error"
    end
  end

  # Raised once, inside a rescue, so it carries its own backtrace and cause
  # before the executor raises it again.
  def raised_app_error
    begin
      raise Errno::ECONNRESET, "inner"
    rescue Errno::ECONNRESET
      raise AppNetworkError, "offline"
    end
  rescue AppNetworkError => e
    e
  end

  class ErrorRecordingHooks
    include Basecamp::Hooks

    attr_reader :request_results, :operation_errors

    def initialize
      @request_results = []
      @operation_errors = []
    end

    def on_request_end(_info, result)
      @request_results << result
    end

    def on_operation_end(_info, result)
      @operation_errors << result.error
    end
  end

  def builtin_cause(error)
    Exception.instance_method(:cause).bind(error).call
  end

  def test_an_executor_error_reaches_the_caller_as_the_same_instance_with_its_cause_and_backtrace
    thrown = raised_app_error
    inner = thrown.cause
    backtrace = thrown.backtrace.dup
    executor = FakeExecutor.new { raise thrown }
    error = assert_raises(AppNetworkError) { account_on(executor).projects.get(project_id: 1) }

    assert_same thrown, error
    assert_kind_of Errno::ECONNRESET, inner
    assert_same inner, builtin_cause(error)
    assert_equal backtrace, error.backtrace
    assert_match(/executor_test\.rb/, error.backtrace.first)
  end

  def test_an_executor_error_raised_from_inside_a_callers_rescue_keeps_its_own_cause
    thrown = AppNetworkError.new("offline")
    executor = FakeExecutor.new { raise thrown }
    error = begin
      raise ArgumentError, "the caller's own"
    rescue ArgumentError
      assert_raises(AppNetworkError) { account_on(executor).projects.get(project_id: 1) }
    end

    assert_same thrown, error
    assert_kind_of ArgumentError, builtin_cause(error), "Ruby sets $! as the cause at the executor's raise"
  end

  def test_hooks_see_the_same_instance_the_caller_gets
    thrown = raised_app_error
    hooks = ErrorRecordingHooks.new
    executor = FakeExecutor.new { raise thrown }
    error = assert_raises(AppNetworkError) { account_on(executor, hooks: hooks).projects.get(project_id: 1) }

    assert_same thrown, error
    assert_equal 1, hooks.request_results.size
    result = hooks.request_results.first
    assert_same thrown, result.error
    assert_nil result.status_code
    assert_nil result.retry_after
    assert_equal [ thrown ], hooks.operation_errors
    assert(hooks.operation_errors.all? { |e| e.equal?(thrown) })
  end

  def test_typed_outcomes_still_map_beside_the_pass_through
    miss = FakeExecutor.new { raise Basecamp::Executor::CacheMiss }
    assert_raises(Basecamp::CacheMissError) { account_on(miss).projects.get(project_id: 1) }

    timeout = FakeExecutor.new { raise Basecamp::Executor::Timeout }
    error = assert_raises(Basecamp::NetworkError) { account_on(timeout).projects.get(project_id: 1) }
    assert error.retryable?

    verdict = Basecamp::NetworkError.new("from a wrapped default executor")
    passing = FakeExecutor.new { raise verdict }
    assert_same verdict, assert_raises(Basecamp::NetworkError) { account_on(passing).projects.get(project_id: 1) }
  end

  def test_a_download_hop_one_executor_error_is_still_the_opaque_network_error
    thrown = raised_app_error
    hooks = ErrorRecordingHooks.new
    executor = FakeExecutor.new { raise thrown }
    error = assert_raises(Basecamp::NetworkError) do
      account_on(executor, hooks: hooks).download_url("#{BASE_URL}/#{ACCOUNT_ID}/blobs/abc/download/f.pdf?sig=SECRET")
    end

    assert_equal "Network error", error.message
    assert error.retryable?
    assert_nil error.cause
    assert_nil builtin_cause(error)
    hook_error = hooks.request_results.fetch(0).error
    assert_same error, hook_error, "on_request_end gets the projection the caller gets"
    assert_not hook_error.equal?(thrown)
  end

  def test_a_page_walk_surfaces_an_executor_error_on_a_later_page_unchanged
    thrown = raised_app_error
    page2 = "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?page=2"
    executor = FakeExecutor.new do |request|
      raise thrown if request.url == page2

      reply(200, '[{"id":1}]', { "Link" => "<#{page2}>; rel=\"next\"" })
    end

    assert_same thrown, assert_raises(AppNetworkError) { account_on(executor).projects.list.to_a }
  end

  def test_edit_composites_pass_an_executor_error_through_unchanged
    todo = { "id" => 1, "content" => "Old", "description" => "", "assignees" => [],
             "completion_subscribers" => [], "due_on" => nil, "starts_on" => nil }
    %w[GetTodo ReplaceTodo].each do |failing|
      thrown = raised_app_error
      executor = FakeExecutor.new do |request|
        raise thrown if request.operation_id == failing

        reply(200, JSON.generate(todo))
      end
      error = assert_raises(AppNetworkError) do
        account_on(executor).todos.edit(todo_id: 1) { |t| t.content = "New" }
      end

      assert_same thrown, error, failing
    end
  end

  # Campfire discovery reads a 404 as "not here, try the next": a foreign
  # error must not be read as one, nor swallowed by the search.
  def test_chat_line_discovery_passes_an_executor_error_through_its_not_found_branches
    project = { "id" => 3, "dock" => [ { "name" => "chat", "id" => 77, "enabled" => true } ] }
    %w[GetProject GetCampfireLine].each do |failing|
      thrown = raised_app_error
      executor = FakeExecutor.new do |request|
        raise thrown if request.operation_id == failing

        request.operation_id == "GetProject" ? reply(200, JSON.generate(project)) : reply(200, "[]")
      end
      error = assert_raises(AppNetworkError) do
        account_on(executor).recordings.summarize(bucket_id: 3, recording_id: 5, recording_type: "Chat::Lines::Text")
      end

      assert_same thrown, error, failing
    end
  end

  # The default executor throws mapped SDK errors, so an app executor that
  # wraps it (to log, say) surfaces a transport failure exactly as a client
  # with no executor does: a NetworkError, not the raw Faraday error.
  # The token provider is the app's code: what it raises reaches the caller as
  # itself, wrapped or not, as it does from a client with no executor, unless
  # it is shaped like a section 13 outcome (the next test).
  def test_a_wrapped_default_executors_token_provider_error_is_its_own
    thrown = RuntimeError.new("keychain locked")
    failing = Object.new
    failing.define_singleton_method(:access_token) { raise thrown }
    failing.define_singleton_method(:refreshable?) { false }
    config = Basecamp::Config.new(base_url: BASE_URL, max_retries: 1, timeout: 5)
    inner = Basecamp::DefaultExecutor.new(config: config, token_provider: failing)
    wrapped = Basecamp::Client.new(config: config, executor: ->(request) { inner.call(request) }).for_account(ACCOUNT_ID)
    default = Basecamp::Client.new(config: config, token_provider: failing).for_account(ACCOUNT_ID)

    assert_same thrown, assert_raises(RuntimeError) { wrapped.projects.get(project_id: 1) }
    assert_same thrown, assert_raises(RuntimeError) { default.projects.get(project_id: 1) }
  end

  # SPEC section 13: the client reads what an executor raises by its shape and
  # cannot tell whose code inside raised it, so a token provider's
  # Net::ReadTimeout (a ::Timeout::Error) reads as the Timeout outcome through
  # a wrapping executor, as any executor's would.
  def test_a_wrapped_default_executors_timeout_shaped_token_provider_error_reads_as_timeout
    thrown = Net::ReadTimeout.new("token endpoint")
    failing = Object.new
    failing.define_singleton_method(:access_token) { raise thrown }
    failing.define_singleton_method(:refreshable?) { false }
    config = Basecamp::Config.new(base_url: BASE_URL, max_retries: 1, timeout: 5)
    inner = Basecamp::DefaultExecutor.new(config: config, token_provider: failing)
    wrapped = Basecamp::Client.new(config: config, executor: ->(request) { inner.call(request) }).for_account(ACCOUNT_ID)

    error = assert_raises(Basecamp::NetworkError) { wrapped.projects.get(project_id: 1) }

    assert_equal "Request timed out", error.message
    assert_predicate error, :retryable?
  end

  def test_a_wrapped_default_executor_surfaces_transport_failures_as_the_default_stack_does
    single = Basecamp::Config.new(base_url: BASE_URL, max_retries: 1, timeout: 5)
    inner = Basecamp::DefaultExecutor.new(config: single, token_provider: token_provider)
    wrapper = ->(request) { inner.call(request) }
    clients = {
      default: Basecamp::Client.new(config: single, token_provider: token_provider).for_account(ACCOUNT_ID),
      wrapped: Basecamp::Client.new(config: single, executor: wrapper).for_account(ACCOUNT_ID)
    }
    calls = {
      get: [ :get, %r{/projects/1}, ->(account) { account.projects.get(project_id: 1) } ],
      upload: [ :post, %r{/attachments}, ->(account) { account.attachments.create(data: "abc", content_type: "image/png", name: "a.png") } ]
    }
    failures = { refused: ->(stub) { stub.to_raise(Errno::ECONNREFUSED) }, timeout: ->(stub) { stub.to_timeout } }

    calls.each do |call_name, (verb, path, call)|
      failures.each do |failure_name, failure|
        seen = clients.transform_values do |account|
          WebMock.reset!
          failure.call(stub_request(verb, path))
          error = assert_raises(Basecamp::NetworkError, "#{call_name} #{failure_name}") { call.call(account) }
          [ error.class, error.message, error.cause.class, error.retryable? ]
        end

        assert_equal seen[:default], seen[:wrapped], "#{call_name} #{failure_name}"
      end
    end
  end

  # --- hooks ---------------------------------------------------------------

  def test_hooks_fire_once_with_attempt_one_and_never_retry
    hooks = RecordingHooks.new
    executor = FakeExecutor.new { reply(503) }
    assert_raises(Basecamp::ApiError) { account_on(executor, hooks: hooks).projects.get(project_id: 1) }

    assert_equal [ [ :start, "GET", 1 ], [ :end, 1, 503, Basecamp::ErrorCode::API ] ], hooks.events
  end

  # --- walks and downloads -------------------------------------------------

  def test_a_walk_executes_once_per_page
    page2 = "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?page=2"
    executor = FakeExecutor.new do |request|
      if request.url.include?("page=2")
        reply(200, '[{"id":2}]')
      else
        reply(200, '[{"id":1}]', { "Link" => "<#{page2}>; rel=\"next\"" })
      end
    end
    ids = account_on(executor).projects.list.map { |project| project["id"] }

    assert_equal [ 1, 2 ], ids
    assert_equal [ "#{BASE_URL}/#{ACCOUNT_ID}/projects.json", page2 ], executor.requests.map(&:url)
    assert(executor.requests.all? { |r| r.operation_id == "ListProjects" })
  end

  # SPEC §13 walk rule: a next link resolves against the page's final URL and
  # is validated against the configured base URL, refused as the default
  # stack refuses it.
  def default_stack_walk_error(link)
    stub_request(:get, "#{BASE_URL}/#{ACCOUNT_ID}/projects.json")
      .to_return(status: 200, body: '[{"id":1}]', headers: { "Link" => "<#{link}>; rel=\"next\"" })
    create_client.for_account(ACCOUNT_ID).projects.list.to_a
    flunk "the default stack followed #{link}"
  rescue Basecamp::Error => e
    e
  end

  def test_a_walk_refuses_a_relative_link_off_a_page_redirected_to_another_origin_as_the_default_stack_does
    elsewhere = "https://elsewhere.example/#{ACCOUNT_ID}/projects.json"
    executor = FakeExecutor.new do |request|
      Basecamp::ExecutorResponse.new(status: 200, body: '[{"id":1}]', url: elsewhere,
        headers: { "Link" => "</#{ACCOUNT_ID}/projects.json?page=2>; rel=\"next\"" })
    end
    error = assert_raises(Basecamp::Error) { account_on(executor).projects.list.to_a }
    expected = default_stack_walk_error("#{elsewhere}?page=2")

    assert_equal 1, executor.requests.size, "the link off the API origin is not followed"
    assert_equal [ expected.class, expected.message ], [ error.class, error.message ]
  end

  def test_a_walk_follows_an_absolute_link_back_to_the_api_origin_after_a_redirect
    page2 = "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?page=2"
    executor = FakeExecutor.new do |request|
      if request.url == page2
        reply(200, '[{"id":2}]')
      else
        Basecamp::ExecutorResponse.new(status: 200, body: '[{"id":1}]', url: "https://elsewhere.example/p.json",
          headers: { "Link" => "<#{page2}>; rel=\"next\"" })
      end
    end

    assert_equal [ 1, 2 ], account_on(executor).projects.list.map { |project| project["id"] }
    assert_equal page2, executor.requests[1].url
  end

  # Go's TestExecutor_WalksResolveAgainstFinalURLAndCheckTheAPIOrigin, over
  # the bare-array walk and the wrapped one (SPEC §8): a link resolves against
  # the final URL an executor reports, but is checked against the URL the SDK
  # requested, so a foreign final URL with no redirect behind it cannot move
  # the walk off the API origin.
  WALK_CASES = {
    "list" => [ '[{"id":1}]', ->(account) { account.projects.list.to_a } ],
    "person_progress" => [ '{"person":{"id":1},"events":[]}',
      ->(account) { account.reports.person_progress(person_id: 1)["events"].to_a } ]
  }.freeze

  def final_url_executor(body, finals, links)
    FakeExecutor.new do |request|
      index = @walk_requests
      @walk_requests += 1
      headers = links[index] ? { "Link" => "<#{links[index]}>; rel=\"next\"" } : {}
      Basecamp::ExecutorResponse.new(status: 200, body: body, url: finals[index] || request.url, headers: headers)
    end
  end

  def default_stack_wrapped_walk_error(body, path, link)
    stub_request(:get, "#{BASE_URL}/#{ACCOUNT_ID}#{path}")
      .to_return(status: 200, body: body, headers: { "Link" => "<#{link}>; rel=\"next\"" })
    yield create_client.for_account(ACCOUNT_ID)
    flunk "the default stack followed #{link}"
  rescue Basecamp::Error => e
    e
  end

  WALK_PATHS = { "list" => "/projects.json", "person_progress" => "/reports/users/progress/1.json" }.freeze

  def test_walks_resolve_links_against_each_pages_final_url
    WALK_CASES.each do |name, (body, walk)|
      @walk_requests = 0
      finals = [ "#{BASE_URL}/#{ACCOUNT_ID}/moved/first.json", "#{BASE_URL}/#{ACCOUNT_ID}/elsewhere/second.json" ]
      executor = final_url_executor(body, finals, [ "next.json?page=2", "after.json?page=3" ])
      walk.call(account_on(executor))

      assert_equal [ "#{BASE_URL}/#{ACCOUNT_ID}/moved/next.json?page=2",
        "#{BASE_URL}/#{ACCOUNT_ID}/elsewhere/after.json?page=3" ], executor.requests.drop(1).map(&:url), name
    end
  end

  # The bare-array walk's case is test_a_walk_follows_an_absolute_link_back_to_the_api_origin_after_a_redirect.
  def test_walks_follow_an_absolute_link_back_to_the_api_origin_from_a_foreign_final_url
    WALK_CASES.slice("person_progress").each do |name, (body, walk)|
      @walk_requests = 0
      back = "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?page=2"
      executor = final_url_executor(body, [ "https://mirror.example.com/#{ACCOUNT_ID}/first.json" ], [ back ])
      walk.call(account_on(executor))

      assert_equal [ 2, back ], [ executor.requests.size, executor.requests.last.url ], name
    end
  end

  def test_walks_refuse_a_link_on_a_foreign_final_urls_origin_as_the_default_stack_does
    WALK_CASES.each do |name, (body, walk)|
      # The bare-array walk's relative case is
      # test_a_walk_refuses_a_relative_link_off_a_page_redirected_to_another_origin_as_the_default_stack_does.
      links = [ "https://mirror.example.com/#{ACCOUNT_ID}/next.json?page=2" ]
      links.unshift("next.json?page=2") unless name == "list"
      links.each do |link|
        @walk_requests = 0
        executor = final_url_executor(body, [ "https://mirror.example.com/#{ACCOUNT_ID}/first.json" ], [ link ])
        error = assert_raises(Basecamp::Error) { walk.call(account_on(executor)) }
        WebMock.reset!
        expected = default_stack_wrapped_walk_error(body, WALK_PATHS[name],
          "https://mirror.example.com/#{ACCOUNT_ID}/next.json?page=2") { |account| walk.call(account) }

        assert_equal 1, executor.requests.size, "#{name} #{link}"
        assert_equal [ expected.class, expected.message ], [ error.class, error.message ], "#{name} #{link}"
      end
    end
  end

  def test_walks_check_a_followed_pages_link_against_the_url_requested_not_its_final_url
    WALK_CASES.each do |name, (body, walk)|
      @walk_requests = 0
      mirror = "https://mirror.example.com/#{ACCOUNT_ID}"
      executor = final_url_executor(body, [ nil, "#{mirror}/second.json" ],
        [ "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?page=2", "#{mirror}/third.json?page=3" ])

      assert_raises(Basecamp::ApiError, name) { walk.call(account_on(executor)) }
      assert_equal 2, executor.requests.size, name
    end
  end

  # --- page siblings take request options (SPEC §13, §8) ---------------------

  def page_options
    Basecamp::RequestOptions.new(values: { VALUES_KEY => :page },
      headers: { "X-Page" => "yes", "Cache-Control" => "only-if-cached" })
  end

  def test_a_page_sibling_hands_its_request_options_to_the_executor
    executor = FakeExecutor.new { |_request| reply(200, '[{"id":1}]') }
    account = account_on(executor)
    options = page_options
    account.projects.list_page(request_options: options)
    account.projects.list_page(continuation: "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?page=2", request_options: options)

    assert_equal 2, executor.requests.size
    executor.requests.each do |request|
      assert_same options, request.request_options
      assert_equal [ "yes", "only-if-cached" ], [ request.header("X-Page"), request.header("Cache-Control") ]
    end
  end

  def test_a_wrapped_page_sibling_hands_its_request_options_to_the_executor
    executor = FakeExecutor.new { |_request| reply(200, '{"person":{"id":1},"events":[]}') }
    options = page_options
    account_on(executor).reports.person_progress_page(person_id: 1, request_options: options)

    assert_same options, executor.requests.first.request_options
    assert_equal "only-if-cached", executor.requests.first.header("Cache-Control")
  end

  def test_a_page_sibling_maps_a_cache_only_miss_to_cache_miss
    executor = FakeExecutor.new { |_request| reply(504, "") }

    assert_raises(Basecamp::CacheMissError) do
      account_on(executor).projects.list_page(request_options: page_options)
    end
  end

  def test_a_page_sibling_sends_its_request_options_on_the_default_stack
    stub = stub_request(:get, "#{BASE_URL}/#{ACCOUNT_ID}/projects.json")
      .with(headers: { "X-Page" => "yes", "Cache-Control" => "only-if-cached" })
      .to_return(status: 200, body: "[]")
    create_client.for_account(ACCOUNT_ID).projects.list_page(request_options: page_options)

    assert_requested stub
  end

  def test_a_blank_executor_url_is_no_url
    assert_nil Basecamp::ExecutorResponse.new(status: 200, url: "").url
    assert_nil Basecamp::ExecutorResponse.new(status: 200, url: "  ").url

    duck = Struct.new(:status, :headers, :body, :url)
    page2 = "#{BASE_URL}/#{ACCOUNT_ID}/projects.json?page=2"
    executor = FakeExecutor.new do |request|
      if request.url == page2
        duck.new(200, {}, '[{"id":2}]', "")
      else
        duck.new(200, { "Link" => "</#{ACCOUNT_ID}/projects.json?page=2>; rel=\"next\"" }, '[{"id":1}]', "")
      end
    end
    assert_equal [ 1, 2 ], account_on(executor).projects.list.map { |project| project["id"] }
    assert_equal page2, executor.requests[1].url

    redirect = FakeExecutor.new { duck.new(302, { "Location" => "/moved?sig=x" }, "", "") }
    error = assert_raises(Basecamp::ApiError) { account_on(redirect).projects.get(project_id: 1) }
    assert_equal "Redirect (HTTP 302) to #{BASE_URL} not followed", error.message
  end

  def test_download_hop_one_goes_through_the_executor_and_hop_two_does_not
    signed = "https://storage.example.com/signed/file.pdf?sig=abc"
    stub_request(:get, signed).to_return(status: 200, body: "PDF", headers: { "Content-Type" => "application/pdf" })
    executor = FakeExecutor.new { reply(302, "", { "Location" => signed }) }
    result = account_on(executor).download_url("#{BASE_URL}/#{ACCOUNT_ID}/blobs/abc/download/file.pdf")

    assert_equal "PDF", result.body
    assert_equal 1, executor.requests.size
    assert_equal "DownloadURL", executor.requests.first.operation_id
    assert_requested :get, signed, times: 1
  end

  def test_credentialed_absolute_reads_are_refused
    client = Basecamp::Client.new(config: config, executor: FakeExecutor.new)
    assert_raises(Basecamp::UsageError) { client.authorization.get }
  end

  # --- composites: options reach every constituent request -----------------

  EDIT_READS = %w[GetTodo GetTodolistOrGroup GetDocument GetScheduleEntry].freeze
  VALUES_KEY = Object.new.freeze

  def composite_options
    Basecamp::RequestOptions.new(values: { VALUES_KEY => :mine },
      headers: { "X-Composite" => "yes", "cache-control" => "max-age=600" })
  end

  # Every request carries the caller's options. An edit composite's read
  # (SPEC §18 rule 7) carries the same values and headers, but always sends
  # Cache-Control: no-cache in place of the caller's.
  def assert_options_reach(requests, options)
    requests.each do |request|
      if EDIT_READS.include?(request.operation_id)
        read = request.request_options
        assert_same options.values, read.values, request.operation_id
        assert_equal "yes", read.headers["X-Composite"], request.operation_id
        assert_equal "no-cache", request.header("Cache-Control"), request.operation_id
        assert_equal 1, request.headers.count { |name, _| name.casecmp?("Cache-Control") }, request.operation_id
      else
        assert_same options, request.request_options, request.operation_id
        assert_equal "max-age=600", request.header("Cache-Control"), request.operation_id
      end
    end
  end

  def test_edit_passes_options_to_the_read_and_the_write
    todo = { "id" => 1, "content" => "Old", "description" => "", "assignees" => [],
             "completion_subscribers" => [], "due_on" => nil, "starts_on" => nil }
    executor = FakeExecutor.new { |request| reply(200, JSON.generate(todo)) if request }
    options = composite_options
    account_on(executor).todos.edit(todo_id: 1, request_options: options) { |t| t.content = "New" }

    assert_equal %w[GetTodo ReplaceTodo], executor.requests.map(&:operation_id)
    assert_options_reach executor.requests, options
  end

  def test_update_passes_options_to_its_one_write
    executor = FakeExecutor.new { |request| reply(200, JSON.generate({ "id" => 1 })) if request }
    options = composite_options
    account_on(executor).todos.update(todo_id: 1, content: "New", request_options: options)

    assert_equal %w[ReplaceTodo], executor.requests.map(&:operation_id)
    assert_options_reach executor.requests, options
  end

  def test_each_composite_passes_options_to_each_constituent_request
    options = composite_options
    bodies = {
      "GetTodolistOrGroup" => { "name" => "List", "description" => "" },
      "GetDocument" => { "title" => "Doc", "content" => "" },
      "GetScheduleEntry" => { "id" => 1, "summary" => "Meet", "starts_at" => "2026-01-01T00:00:00Z",
                              "ends_at" => "2026-01-01T01:00:00Z", "description" => "", "all_day" => false,
                              "participants" => [] },
      "GetPerson" => { "id" => 9, "attachable_sgid" => person_sgid(9), "name" => "Nine" },
      "GetComment" => { "id" => 5, "bucket" => { "id" => 3 }, "content" => "" }
    }
    executor = FakeExecutor.new { |request| reply(200, JSON.generate(bodies.fetch(request.operation_id, {}))) }
    account = account_on(executor)

    account.todolists.edit(id: 1, request_options: options) { |list| list.name = "New" }
    account.documents.edit(document_id: 1, request_options: options) { |doc| doc.title = "New" }
    account.schedules.edit_entry(entry_id: 1, request_options: options) { |entry| entry.summary = "New" }
    account.cards.update(card_id: 1, title: "New", request_options: options)
    account.comments.create_with_mentions(recording_id: 1, content: "Hi", person_ids: [ 9 ],
      request_options: options)
    account.recordings.summarize(bucket_id: 3, recording_id: 5, recording_type: "Comment", request_options: options)

    assert_equal %w[
      GetTodolistOrGroup UpdateTodolistOrGroup GetDocument ReplaceDocument GetScheduleEntry ReplaceScheduleEntry
      UpdateCard GetPerson CreateComment GetComment
    ], executor.requests.map(&:operation_id)
    assert_options_reach executor.requests, options
  end

  def test_chat_line_summary_passes_options_to_the_discovery_reads
    options = composite_options
    project = { "id" => 3, "dock" => [ { "name" => "chat", "id" => 77, "enabled" => true } ] }
    line = { "id" => 5, "bucket" => { "id" => 3 }, "content" => "hello", "parent" => { "id" => 77 } }
    executor = FakeExecutor.new do |request|
      case request.operation_id
      when "GetProject" then reply(200, JSON.generate(project))
      when "GetCampfireLine" then reply(200, JSON.generate(line))
      else reply(200, "[]")
      end
    end
    account_on(executor).recordings.summarize(bucket_id: 3, recording_id: 5, recording_type: "Chat::Lines::Text",
      request_options: options)

    assert_includes executor.requests.map(&:operation_id), "GetProject"
    assert_includes executor.requests.map(&:operation_id), "GetCampfireLine"
    assert_options_reach executor.requests, options
  end

  def test_chat_line_summary_passes_options_to_the_ping_and_listing_reads
    options = composite_options
    ping = { "id" => 3, "room_url" => "#{BASE_URL}/#{ACCOUNT_ID}/chats/77.json" }
    listing = [ { "id" => 88, "bucket" => { "id" => 3 } } ]
    line = { "id" => 5, "bucket" => { "id" => 3 }, "content" => "hello", "parent" => { "id" => 88 } }
    executor = FakeExecutor.new do |request|
      case request.operation_id
      when "GetProject" then reply(404)
      when "GetPing" then reply(200, JSON.generate(ping))
      when "ListCampfires" then reply(200, JSON.generate(listing))
      when "GetCampfireLine"
        request.url.include?("/chats/88/") ? reply(200, JSON.generate(line)) : reply(404)
      else reply(500)
      end
    end
    account_on(executor).recordings.summarize(bucket_id: 3, recording_id: 5, recording_type: "Chat::Lines::Text",
      request_options: options)

    assert_equal %w[GetCampfireLine GetPing GetProject ListCampfires], executor.requests.map(&:operation_id).uniq.sort
    assert_options_reach executor.requests, options
  end

  def test_edit_composites_pass_options_to_the_read_and_the_write
    options = composite_options
    bodies = {
      "GetTodo" => { "content" => "Old", "description" => "", "assignees" => [], "completion_subscribers" => [] },
      "GetTodolistOrGroup" => { "name" => "List", "description" => "" }
    }
    executor = FakeExecutor.new { |request| reply(200, JSON.generate(bodies.fetch(request.operation_id, {}))) }
    account = account_on(executor)
    account.todos.edit(todo_id: 1, request_options: options) { |todo| todo.content = "New" }
    account.todolists.edit(id: 1, request_options: options) { |list| list.name = "New" }

    assert_equal %w[GetTodo ReplaceTodo GetTodolistOrGroup UpdateTodolistOrGroup], executor.requests.map(&:operation_id)
    assert_options_reach executor.requests, options
  end

  # An app executor with its own response cache: a GET is served from it
  # unless the request says Cache-Control: no-cache. The origin is a Hash.
  class CachingExecutor
    attr_reader :origin_hits, :writes

    def initialize(origin)
      @origin = origin
      @cache = {}
      @origin_hits = 0
      @writes = []
    end

    def call(request)
      if request.method == "GET"
        cached = @cache[request.url]
        no_cache = request.header("Cache-Control").to_s.include?("no-cache")
        cached && !no_cache ? cached : fetch(request)
      else
        @writes << JSON.parse(request.body.read_all)
        Basecamp::ExecutorResponse.new(status: 200, body: JSON.generate(@origin))
      end
    end

    private

    def fetch(request)
      @origin_hits += 1
      @cache[request.url] = Basecamp::ExecutorResponse.new(status: 200, body: JSON.generate(@origin))
    end
  end

  def test_an_edit_reads_past_an_app_cache
    origin = { "id" => 1, "content" => "Old", "description" => "first", "assignees" => [],
               "completion_subscribers" => [], "due_on" => nil, "starts_on" => nil }
    executor = CachingExecutor.new(origin)
    account = account_on(executor)
    options = Basecamp::RequestOptions.new(headers: { "Cache-Control" => "max-age=600" })

    account.todos.get(todo_id: 1, request_options: options)          # primes the app's cache
    origin["description"] = "changed elsewhere"                       # a concurrent edit
    assert_equal "first", account.todos.get(todo_id: 1)["description"] # still served stale

    seen = nil
    account.todos.edit(todo_id: 1, request_options: options) do |t|
      seen = t.description
      t.content = "New"
    end

    assert_equal 2, executor.origin_hits
    assert_equal "changed elsewhere", seen
    assert_equal({ "content" => "New" }, executor.writes.last)
  end

  def test_a_read_only_composite_keeps_the_callers_cache_control
    executor = FakeExecutor.new { reply(200, JSON.generate({ "id" => 5, "bucket" => { "id" => 3 }, "content" => "" })) }
    options = composite_options
    account_on(executor).recordings.summarize(bucket_id: 3, recording_id: 5, recording_type: "Comment",
      request_options: options)

    assert_equal "max-age=600", executor.requests.first.header("Cache-Control")
  end

  # --- identities ------------------------------------------------------------

  # One client serving identities an app executor routes on a per-call value
  # or, with none, on current[:who]: state the SDK never sees, as an app's
  # "current account" would be. Each identity's project dock lists only its own
  # Campfire, and only that Campfire holds the line for it.
  def identity_executor(docks, seen, current = { who: :default })
    FakeExecutor.new do |request|
      who = request.request_options.values.fetch(:identity) { current[:who] }
      path = URI(request.url).path
      seen << [ who, path ]
      campfire = path[%r{/chats/(\d+)/lines/5\.json\z}, 1]&.to_i
      if path.end_with?("/projects/3.json")
        reply(200, JSON.generate({ "id" => 3, "dock" => [ { "name" => "chat", "id" => docks.fetch(who), "enabled" => true } ] }))
      elsif campfire == docks.fetch(who)
        reply(200, JSON.generate({ "id" => 5, "bucket" => { "id" => 3 }, "content" => "hello", "parent" => { "id" => campfire } }))
      else
        reply(404)
      end
    end
  end

  def summarize_line(recordings, options = nil)
    recordings.summarize(bucket_id: 3, recording_id: 5, recording_type: "Chat::Lines::Text", request_options: options)
  end

  def test_two_identities_through_one_client_never_share_the_campfire_index
    seen = []
    recordings = account_on(identity_executor({ a: 77, b: 88, default: 99 }, seen)).recordings

    assert_equal 77, summarize_line(recordings, Basecamp::RequestOptions.new(values: { identity: :a }))["campfire_id"]
    assert_equal 88, summarize_line(recordings, Basecamp::RequestOptions.new(values: { identity: :b }))["campfire_id"]
    assert_equal [ "/#{ACCOUNT_ID}/projects/3.json", "/#{ACCOUNT_ID}/chats/88/lines/5.json" ],
      seen.select { |who, _| who == :b }.map(&:last), "B reads its own dock and never tries A's Campfire"

    # A plain call sees nothing either identity loaded, and under an app
    # executor even plain calls (a non-cache header included) read their own.
    assert_equal 99, summarize_line(recordings)["campfire_id"]
    assert_equal 99, summarize_line(recordings, Basecamp::RequestOptions.new(headers: { "X-Request-Tag" => "t" }))["campfire_id"]
    assert_equal [ "/#{ACCOUNT_ID}/projects/3.json", "/#{ACCOUNT_ID}/chats/99/lines/5.json" ] * 2,
      seen.select { |who, _| who == :default }.map(&:last), "each plain call reads its own dock"
  end

  def test_an_executor_choosing_the_identity_from_its_own_state_never_shares_the_campfire_index
    seen = []
    current = { who: :a }
    recordings = account_on(identity_executor({ a: 77, b: 88 }, seen, current)).recordings

    # No request options at all: the executor alone knows who is calling.
    assert_equal 77, summarize_line(recordings)["campfire_id"]
    current[:who] = :b
    assert_equal 88, summarize_line(recordings)["campfire_id"]
    assert_equal [ "/#{ACCOUNT_ID}/projects/3.json", "/#{ACCOUNT_ID}/chats/88/lines/5.json" ],
      seen.select { |who, _| who == :b }.map(&:last), "B reads its own dock and never tries A's Campfire"
  end

  # --- retry policy --------------------------------------------------------

  def test_the_request_carries_the_operations_own_retry_policy
    executor = FakeExecutor.new
    account = account_on(executor)
    account.projects.get(project_id: 1)
    account.account.update_account_name(name: "N")
    account.embeds.create(url: "https://example.com")
    account.cards.create(column_id: 1, title: "T")
    policies = executor.requests.to_h { |r| [ r.operation_id, r.retry_policy ] }

    assert_equal Basecamp::RetryPolicy.new(max_attempts: 3, retry_on: [ 429, 503 ], base_delay_ms: 1000,
      backoff: "exponential"), policies["GetProject"]
    # Ruby's default stack retries only GETs, so no other method is resent,
    # whatever its idempotent trait or declared maxAttempts.
    assert_equal 1, policies["UpdateAccountName"].max_attempts, "an idempotent PUT: the default stack sends it once"
    assert_equal [ 503 ], policies["CreateEmbed"].retry_on
    assert_equal 1, policies["CreateEmbed"].max_attempts, "an idempotent POST: the default stack sends it once"
    assert_equal 1, policies["CreateCard"].max_attempts, "not idempotent: one attempt"
    assert_not policies["CreateCard"].retries?(503)
    assert policies["GetProject"].retries?(429)
    assert policies["GetProject"].retry_on.frozen?
  end

  def test_the_executor_is_still_called_once_whatever_the_retry_policy
    executor = FakeExecutor.new { reply(503) }
    assert_raises(Basecamp::ApiError) { account_on(executor).projects.get(project_id: 1) }

    assert_equal 3, executor.requests.first.retry_policy.max_attempts
    assert_equal 1, executor.requests.size
  end

  def test_a_download_carries_the_download_status_set
    executor = FakeExecutor.new { reply(200, "x") }
    account_on(executor).download_url("#{BASE_URL}/#{ACCOUNT_ID}/blobs/abc/download/f.txt")

    assert_equal Basecamp::Http::DOWNLOAD_RETRY_ON, executor.requests.first.retry_policy.retry_on
  end

  # --- downloads, continued -------------------------------------------------

  def test_a_download_whose_executor_followed_the_redirect_is_the_file
    executor = FakeExecutor.new { reply(200, "PDF", { "Content-Type" => "application/pdf", "Content-Length" => "3" }) }
    result = account_on(executor).download_url("#{BASE_URL}/#{ACCOUNT_ID}/blobs/abc/download/file.pdf")

    assert_equal "PDF", result.body
    assert_equal "application/pdf", result.content_type
    assert_equal 3, result.content_length
    assert_equal 1, executor.requests.size
    assert_not_requested :get, %r{storage}
  end

  # --- streaming bodies ----------------------------------------------------

  def test_attachment_create_hands_a_request_body_to_the_executor
    executor = FakeExecutor.new { reply(201, '{"attachable_sgid":"x"}') }
    body = Basecamp::RequestBody.stream(length: 3) { StringIO.new("abc") }
    account_on(executor).attachments.create(data: body, content_type: "image/png", name: "a.png")

    request = executor.requests.first
    assert_equal "CreateAttachment", request.operation_id
    assert_equal "image/png", request.header("Content-Type")
    assert_equal :stream, request.body.kind
    assert_equal 3, request.body.length
    assert_equal "abc", request.body.read_all
  end

  def test_default_stack_streams_a_file_body_with_its_length_and_progress
    Tempfile.create("upload") do |f|
      f.write("x" * 4096)
      f.flush
      progress = []
      stub = stub_request(:post, %r{/attachments\.json}) \
        .with(body: "x" * 4096, headers: { "Content-Length" => "4096", "Content-Type" => "application/pdf" }) \
        .to_return(status: 201, body: '{"attachable_sgid":"x"}', headers: { "Content-Type" => "application/json" })
      body = Basecamp::RequestBody.file(f.path, on_progress: ->(sent, total) { progress << [ sent, total ] })
      create_account_client.attachments.create(data: body, content_type: "application/pdf", name: "a.pdf")

      assert_requested stub, times: 1
      assert_equal [ 4096, 4096 ], progress.last
    end
  end

  def test_default_stack_reads_a_string_or_io_body_as_before
    stub = stub_request(:post, %r{/chats/5/uploads\.json}).with(body: "raw-bytes") \
      .to_return(status: 201, body: "{}", headers: { "Content-Type" => "application/json" })
    account = create_account_client
    account.campfires.create_upload(campfire_id: 5, data: "raw-bytes", content_type: "text/plain", name: "a.txt")
    account.campfires.create_upload(campfire_id: 5, data: StringIO.new("raw-bytes"), content_type: "text/plain",
      name: "a.txt")

    assert_requested stub, times: 2
  end

  # --- executor conformance ------------------------------------------------

  # Real sockets, with WebMock out of the way entirely: allowing localhost is
  # not enough, since WebMock still buffers a streamed body into a String
  # (and so a Content-Length) to build its request signature.
  def with_loopback
    WebMock.disable!
    yield
  ensure
    WebMock.enable!
  end

  def default_executor(timeout: 5)
    Basecamp::DefaultExecutor.new(config: Basecamp::Config.new(base_url: "http://127.0.0.1", max_retries: 1, timeout: timeout),
      token_provider: token_provider)
  end

  def test_the_default_executor_passes_executor_conformance
    report = with_loopback { Basecamp::ExecutorConformance.run(default_executor) }

    assert report.passed?, report.to_s
    assert_equal %w[
      sends-as-given statuses-pass-through non-idempotent-once write-redirect-not-followed cache-miss revalidation
      error-keeps-stored redirected-read-whole streaming-body read-your-writes fresh-after-store cancellation late-304
      errors-pass-through
    ], report.results.map(&:name)
  end

  def test_an_executor_that_retries_a_non_idempotent_request_fails_conformance
    inner = default_executor
    retrying = ->(request) { inner.call(request).then { |r| r.status >= 500 ? inner.call(request) : r } }
    report = with_loopback { Basecamp::ExecutorConformance.run(retrying, cases: %w[non-idempotent-once]) }

    assert_not report.passed?
    assert_match(/reached the server 2 times/, report["non-idempotent-once"].message)
  end

  def test_an_executor_that_raises_on_an_error_status_fails_conformance
    inner = default_executor
    raising = ->(request) { inner.call(request).tap { |r| raise IOError, "404" if r.status == 404 } }
    report = with_loopback { Basecamp::ExecutorConformance.run(raising, cases: %w[statuses-pass-through]) }

    assert_not report.passed?
    assert_match(/IOError/, report.failures.first.message)
  end

  def test_an_executor_that_drops_headers_fails_conformance
    inner = default_executor
    dropping = ->(request) { inner.call(request.with(headers: request.headers.except("X-Conformance-Caller"))) }
    report = with_loopback { Basecamp::ExecutorConformance.run(dropping, cases: %w[sends-as-given]) }

    assert_not report.passed?
  end

  def test_an_executor_that_swallows_cancellation_fails_conformance
    inner = default_executor
    swallowing = lambda do |request|
      inner.call(request)
    rescue Exception # rubocop:disable Lint/RescueException -- the defect under test
      Basecamp::ExecutorResponse.new(status: 200, body: "{}")
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(swallowing, cases: %w[cancellation]) }

    assert_not report.passed?
  end

  def test_an_executor_that_only_sleeps_fails_cancellation
    # No I/O: the request never reaches the server, so a cancellation the
    # harness delivers proves nothing about the executor's transport.
    sleeper = FakeExecutor.new { sleep 3 }
    report = with_loopback { Basecamp::ExecutorConformance.run(sleeper, cases: %w[cancellation]) }

    assert_not report.passed?
    assert_match(/never reached the server/, report["cancellation"].message)
  end

  def test_an_executor_that_leaves_a_cancelled_send_running_fails_conformance
    # Its timeout outlasts the case's wait for the close, so the detached send
    # ends on the suite's release rather than on its own timeout.
    default = default_executor(timeout: 15)
    detached = []
    # Hands the caller its cancellation (Thread#raise interrupts the wait)
    # while the send runs on in a thread of its own, holding the exchange.
    detaching = lambda do |request|
      sender = Thread.new { default.call(request) }
      sender.report_on_exception = false
      detached << sender
      sender.value
    end

    report = with_loopback { Basecamp::ExecutorConformance.run(detaching, cases: %w[cancellation]) }

    assert_match(/cancelling a call held by the server left the request open at the server/,
      report["cancellation"].message)
  ensure
    detached&.each { |sender| sender.join(15) || sender.kill }
  end

  def test_an_executor_that_cancels_one_of_two_held_sends_fails_conformance
    default = default_executor(timeout: 15)
    detached = []
    # Sends the held GET twice at once (a hedge) and, cancelled, cancels only
    # the first send: the second runs on in a thread of its own, holding its
    # exchange. Every other request passes straight to the default executor.
    hedging = lambda do |request|
      next default.call(request) unless request.url.split("?", 2).first.end_with?("/hold")

      Thread.handle_interrupt(Exception => :never) do
        first, second = Array.new(2) { Thread.new { default.call(request) }.tap { |t| t.report_on_exception = false } }
        detached << second
        begin
          Thread.handle_interrupt(Exception => :immediate) { first.value }
        rescue Exception # rubocop:disable Lint/RescueException -- the cancellation, re-raised
          # Gives the second send time to reach the server, as a hedge already
          # in flight would have, before the first one ends.
          sleep 0.2
          first.kill.join(5)
          raise
        end
      end
    end

    report = with_loopback { Basecamp::ExecutorConformance.run(hedging) }

    assert_equal %w[cancellation], report.results.reject(&:passed?).map(&:name), report.to_s
    assert_match(/cancelling a call held by the server left the request open at the server/,
      report["cancellation"].message)
  ensure
    detached&.each { |sender| sender.join(15) || sender.kill }
  end

  def test_an_executor_that_sends_a_cache_only_request_without_only_if_cached_fails_conformance
    default = default_executor
    report = with_loopback { Basecamp::ExecutorConformance.run(stripping_cache_control(default), cases: %w[cache-miss]) }

    assert_match(%r{a cache-only request to /fresh/direct reached the server without only-if-cached},
      report["cache-miss"].message)
  end

  def test_a_client_call_sent_without_only_if_cached_fails_conformance
    default = default_executor
    stripping = stripping_cache_control(default)
    client_only = ->(request) { request.url.end_with?("/fresh/client") ? stripping.call(request) : default.call(request) }

    report = with_loopback { Basecamp::ExecutorConformance.run(client_only, cases: %w[cache-miss]) }

    assert_match(%r{a cache-only request to /fresh/client reached the server without only-if-cached},
      report["cache-miss"].message)
  end

  # Sends a cache-only read uncached, throws the answer away and reports a miss.
  def stripping_cache_control(default)
    lambda do |request|
      if Basecamp::Http.only_if_cached?(request.header("Cache-Control"))
        default.call(request.with(headers: request.headers.reject { |name, _| name.casecmp?("Cache-Control") }))
        raise Basecamp::Executor::CacheMiss
      else
        default.call(request)
      end
    end
  end

  # --- write-redirect-not-followed, error-keeps-stored, redirected-read-whole -

  # Follows every redirect its inner executor returns, writes included, with
  # the same method, headers and body: what a transport that hands back every
  # hop does to a PUT.
  class FollowsRedirects
    def initialize(inner)
      @inner = inner
    end

    def call(request)
      response = @inner.call(request)
      hops = 0
      while response.status.between?(300, 399) && hops < 5 && (location = location_of(response))
        hops += 1
        request = request.with(url: URI.join(request.url, location).to_s)
        response = @inner.call(request)
      end
      response
    end

    private

    def location_of(response)
      response.headers&.find { |name, _| name.to_s.casecmp?("Location") }&.last
    end
  end

  # An app executor with a store of its own, over Net::HTTP, which follows no
  # redirect. A GET carrying only-if-cached is answered from the store or
  # misses; one carrying no-cache goes to the origin; any other GET is
  # answered from the store when it holds the URL. What it stores is its
  # mode's:
  # - :keeps_what_the_origin_sent keeps a 2xx or 3xx as sent; a 5xx leaves
  #   the entry alone;
  # - :stores_every_status (wrong) keeps whatever came back, a 5xx included;
  # - :drops_on_error (wrong) removes the entry on anything but a 2xx or 3xx;
  # - :keeps_redirects_as_200 (wrong) keeps a 3xx as a 200 with its empty body.
  #
  # validates: instead of answering a plain GET from the store, sends every
  # GET that goes out with If-None-Match for the stored entry's ETag, and
  # answers a 304 with that entry. A 304 refreshes the entry it validated
  # only while that entry is still the one stored (SPEC §17 step 2);
  # late_304_unconditional (wrong) writes it back regardless, over any newer
  # entry stored since the request went out.
  #
  # A GET carrying Fresh-After is networkOnly (SPEC §13 "Reads that carry
  # Fresh-After"): it goes out, validated as any other, and its 2xx is
  # stored. No entry keeps Freshness or Fresh-After, and a 304 answered from
  # an entry carries the 304's own. fresh_after: :steps_aside (wrong, the
  # bc3-ios allowlist) sends such a GET bare and stores nothing for it;
  # :answers_from_store (wrong) keys on a cache policy of its own, which
  # these direct requests leave at the default, and ignores every request
  # header: it answers any GET from an entry it holds. keeps_claims
  # (wrong) keeps the response headers whole and answers a 304 with them.
  # strips_answer (wrong) strips the claims from the 200 it returns too.
  class StoringExecutor
    CLAIMS = %w[freshness fresh-after].freeze

    def initialize(mode, validates: false, late_304_unconditional: false, fresh_after: :network_only,
      keeps_claims: false, strips_answer: false, wire: NetHttpExecutor.new)
      @mode = mode
      @validates = validates
      @late_304_unconditional = late_304_unconditional
      @fresh_after = fresh_after
      @keeps_claims = keeps_claims
      @strips_answer = strips_answer
      @wire = wire
      @store = {}
      @answered = []
      @revalidated = 0
      @mutex = Mutex.new
    end

    # How many requests for path the store answered.
    def store_answers(path)
      @mutex.synchronize { @answered.count(path) }
    end

    # How many 304s answered a validator it sent.
    def revalidated
      @mutex.synchronize { @revalidated }
    end

    def call(request)
      directives = @fresh_after == :answers_from_store ? [] : \
        request.header("Cache-Control").to_s.split(",").map { |directive| directive.strip.downcase }
      get = request.method == "GET"
      fresh_after = get && !request.header("Fresh-After").nil?
      if fresh_after && @fresh_after == :steps_aside
        @wire.call(request)
      else
        lookup(request, get, directives, fresh_after && @fresh_after == :network_only)
      end
    end

    private

    def lookup(request, get, directives, network_only)
      prior = get ? @mutex.synchronize { @store[request.url] } : nil
      cache_only = directives.include?("only-if-cached")
      if prior && (cache_only || !(@validates || network_only || directives.include?("no-cache")))
        @mutex.synchronize { @answered << URI(request.url).path }
        prior
      elsif get && cache_only
        raise Basecamp::Executor::CacheMiss
      else
        etag = @validates && prior ? etag_of(prior) : nil
        sent = etag ? request.with(headers: request.headers.merge("If-None-Match" => etag)) : request
        response = @wire.call(sent)
        if response.status == 304 && etag
          @mutex.synchronize { refresh(request.url, prior, etag) }
          @keeps_claims ? prior : prior.with(headers: (prior.headers || {}).merge(claims(response.headers)))
        else
          kept = stored(response)
          @mutex.synchronize { keep(request.url, kept) } if get
          @strips_answer && get ? kept : response
        end
      end
    end

    def claims(headers)
      (headers || {}).select { |name, _| CLAIMS.include?(name.to_s.downcase) }
    end

    # What an entry keeps of a response: all of it but Freshness and
    # Fresh-After, unless keeps_claims.
    def stored(response)
      @keeps_claims ? response : \
        response.with(headers: (response.headers || {}).reject { |name, _| CLAIMS.include?(name.to_s.downcase) })
    end

    def etag_of(response)
      response.headers&.find { |name, _| name.to_s.casecmp?("ETag") }&.last
    end

    # A bare 304 refreshes the entry it validated; otherwise it answers from
    # that entry and stores nothing.
    def refresh(url, prior, etag)
      @revalidated += 1
      live = @store[url]
      @store[url] = prior if @late_304_unconditional || (live && etag_of(live) == etag)
    end

    def keep(url, response)
      kept = response.status.between?(200, 399)
      case @mode
      when :keeps_what_the_origin_sent
        @store[url] = response if kept
      when :stores_every_status
        @store[url] = response
      when :drops_on_error
        kept ? @store[url] = response : @store.delete(url)
      when :keeps_redirects_as_200
        @store[url] = response.status.between?(300, 399) ? response.with(status: 200) : response if kept
      end
    end
  end

  NEW_STORE_CASES = %w[write-redirect-not-followed error-keeps-stored redirected-read-whole].freeze

  def test_an_executor_that_follows_a_writes_redirect_fails_write_redirect_not_followed
    executor = FollowsRedirects.new(default_executor)
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[write-redirect-not-followed]) }
    message = report["write-redirect-not-followed"].message.to_s

    assert_match(/PUT answered 302 was followed: 1 request\(s\) reached its Location/, message)
    assert_match(/POST answered 307 was followed: 1 request\(s\) reached its Location/, message)
    assert_match(/client: the update's 302 was followed: 1 request\(s\) reached its Location/, message)
  end

  def test_an_executor_raising_the_sdks_api_error_for_a_writes_redirect_passes_write_redirect_not_followed
    inner = default_executor
    raising = lambda do |request|
      inner.call(request).tap do |response|
        if request.method != "GET" && response.status.between?(300, 399)
          raise Basecamp::ApiError.from_status(response.status, "Redirect (HTTP #{response.status}) not followed")
        end
      end
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(raising, cases: %w[write-redirect-not-followed]) }

    assert report.passed?, report.to_s
  end

  def test_an_executor_raising_another_error_for_a_writes_redirect_fails_write_redirect_not_followed
    inner = default_executor
    raising = lambda do |request|
      inner.call(request).tap do |response|
        raise IOError, "redirected" if request.method != "GET" && response.status.between?(300, 399)
      end
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(raising, cases: %w[write-redirect-not-followed]) }

    assert_match(/PUT answered 302: executor raised IOError: redirected instead of returning the 302/,
      report["write-redirect-not-followed"].message.to_s)
  end

  def test_a_storing_executor_passes_from_its_store
    executor = StoringExecutor.new(:keeps_what_the_origin_sent)
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: NEW_STORE_CASES) }

    assert report.passed?, report.to_s
    assert_equal 3, executor.store_answers("/1/projects/#{Basecamp::ExecutorConformance::STORED_ID}.json"),
      "the cache-only reads before and after each 5xx came from the store"
    assert_equal 2, executor.store_answers(Basecamp::ExecutorConformance::DOWNLOAD_PATH),
      "reads 2 and 3 were the stored 302"
  end

  def test_an_executor_that_stores_a_stale_read_fails_read_your_writes
    report = with_loopback do
      Basecamp::ExecutorConformance.run(StoringExecutor.new(:keeps_what_the_origin_sent), cases: %w[read-your-writes])
    end

    assert_match(/the cache-only read after it gave .*, not cache_miss/, report["read-your-writes"].message.to_s)
  end

  def test_an_executor_that_drops_fresh_after_fails_read_your_writes
    inner = default_executor
    dropping = lambda do |request|
      inner.call(request).then { |response| response.with(headers: response.headers.reject { |name, _| name.casecmp?("Fresh-After") }) }
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(dropping, cases: %w[read-your-writes]) }

    assert_match(/the read reached the server with Fresh-After \[\]/, report["read-your-writes"].message.to_s)
  end

  def test_an_executor_that_stores_a_5xx_fails_error_keeps_stored
    report = with_loopback do
      Basecamp::ExecutorConformance.run(StoringExecutor.new(:stores_every_status), cases: %w[error-keeps-stored])
    end

    assert_equal [
      "503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy",
      "500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy"
    ].join("; "), report["error-keeps-stored"].message
  end

  def test_an_executor_that_drops_its_entry_on_a_5xx_fails_error_keeps_stored
    report = with_loopback do
      Basecamp::ExecutorConformance.run(StoringExecutor.new(:drops_on_error), cases: %w[error-keeps-stored])
    end

    assert_equal [
      "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone",
      "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone"
    ].join("; "), report["error-keeps-stored"].message
  end

  def test_an_executor_that_rewrites_hop_ones_redirect_fails_redirected_read_whole
    inner = default_executor
    signed = Basecamp::ExecutorConformance::DOWNLOAD_SIGNED_PATH
    [
      [ 302, ->(_origin) { "/elsewhere#{signed}" } ],
      [ 302, ->(_origin) { Basecamp::ExecutorConformance::DOWNLOAD_FILE_PATH } ],
      [ 302, ->(origin) { origin.sub("http://", "http://user@") + signed } ],
      [ 307, ->(_origin) { signed } ]
    ]
      .each do |status, location_for|
        sent = nil
        rewriting = lambda do |request|
          inner.call(request).then do |response|
            sent = location_for.call(request.url[%r{\Ahttp://[^/]+}])
            response.status == 302 ? response.with(status: status, headers: { "Location" => sent }) : response
          end
        end
        report = with_loopback { Basecamp::ExecutorConformance.run(rewriting, cases: %w[redirected-read-whole]) }

        assert_equal (1..3).map { |read|
          "read #{read}: returned #{status} with Location #{sent}, not the redirect the server sent"
        }.join("; "), report["redirected-read-whole"].message
      end
  end

  def test_a_redirect_with_no_body_reads_as_empty
    inner = default_executor
    bodiless = ->(request) { inner.call(request).then { |r| r.status.between?(300, 399) ? r.with(body: nil) : r } }
    report = with_loopback do
      Basecamp::ExecutorConformance.run(bodiless, cases: %w[write-redirect-not-followed redirected-read-whole])
    end

    assert report.passed?, report.to_s
  end

  def test_redirected_read_whole_executes_the_sdks_own_hop_one
    seen = []
    inner = default_executor
    recording = ->(request) { seen << request; inner.call(request) }
    report = with_loopback { Basecamp::ExecutorConformance.run(recording, cases: %w[redirected-read-whole]) }

    assert report.passed?, report.to_s
    assert_equal 3, seen.size
    hop1 = seen.first
    assert_equal "DownloadURL", hop1.operation_id
    assert_equal({ "User-Agent" => Basecamp::Http::USER_AGENT }, hop1.headers)
    assert hop1.idempotent
    assert_equal Basecamp::RetryPolicy.for("DownloadURL", method: "GET", idempotent: true), hop1.retry_policy
    assert_equal Basecamp::Http::DOWNLOAD_RETRY_ON, hop1.retry_policy.retry_on
  end

  def test_an_executor_that_keeps_a_redirect_as_an_empty_200_fails_redirected_read_whole
    report = with_loopback do
      Basecamp::ExecutorConformance.run(StoringExecutor.new(:keeps_redirects_as_200), cases: %w[redirected-read-whole])
    end

    assert_equal [
      "read 2: returned 200 with 0 bytes that are not the file; " \
      "a redirect's empty body kept as a 200 is handed to the caller as the file",
      "read 3: returned 200 with 0 bytes that are not the file; " \
      "a redirect's empty body kept as a 200 is handed to the caller as the file"
    ].join("; "), report["redirected-read-whole"].message
  end

  # The storing executor behind an app's read-retry policy: an idempotent
  # request answered 5xx is resent up to three more times, after real waits
  # (0.1, 0.2, 0.4 s; Ktor's default waits 1, 2, 4 s plus jitter), the way
  # SPEC §13 rule 2 lets an executor resend. Counts attempts and resends by
  # path.
  class SlowRetrying
    WAITS = [ 0.1, 0.2, 0.4 ].freeze

    def initialize(inner)
      @inner = inner
      @attempts = Hash.new(0)
      @resends = Hash.new(0)
      @mutex = Mutex.new
    end

    def attempts(path) = @mutex.synchronize { @attempts[path] }

    def resends(path) = @mutex.synchronize { @resends[path] }

    def call(request)
      WAITS.reduce(attempt(request, @attempts)) do |response, wait|
        if request.idempotent && response.status.between?(500, 599)
          sleep wait
          attempt(request, @attempts, @resends)
        else
          response
        end
      end
    end

    private

    def attempt(request, *counts)
      path = URI(request.url).path
      @mutex.synchronize { counts.each { |count| count[path] += 1 } }
      @inner.call(request)
    end
  end

  def full_suite_failures(executor)
    with_loopback { Basecamp::ExecutorConformance.run(executor) }.results.reject(&:passed).map(&:name)
  end

  def test_a_storing_executor_that_retries_a_5xx_read_passes_what_it_passes_bare
    stored_path = "/1/projects/#{Basecamp::ExecutorConformance::STORED_ID}.json"
    bare_failures = full_suite_failures(StoringExecutor.new(:keeps_what_the_origin_sent))
    storing = StoringExecutor.new(:keeps_what_the_origin_sent)
    retrying = SlowRetrying.new(storing)
    report = with_loopback { Basecamp::ExecutorConformance.run(retrying) }

    assert_not_includes bare_failures, "error-keeps-stored"
    assert_equal bare_failures, report.results.reject(&:passed).map(&:name), report.to_s
    assert report["error-keeps-stored"].passed, report["error-keeps-stored"].message
    assert_equal 3, storing.store_answers(stored_path), "the cache-only reads before and after each 5xx hit the store"
    assert_operator retrying.attempts(stored_path), :>=, 9, "1 first read + 4 for the 503 + 4 for the 500"
    assert_equal 6, retrying.resends(stored_path), "3 resends of the 503 read and 3 of the 500 read"
  end

  def test_a_wrong_storing_executor_that_retries_a_5xx_read_still_fails_error_keeps_stored_as_bare
    %i[stores_every_status drops_on_error].each do |mode|
      bare, retried = [ StoringExecutor.new(mode), SlowRetrying.new(StoringExecutor.new(mode)) ].map do |executor|
        with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[error-keeps-stored]) }
      end

      assert_not retried["error-keeps-stored"].passed, mode.to_s
      assert_equal bare["error-keeps-stored"].message, retried["error-keeps-stored"].message, mode.to_s
    end
  end

  # Keeps the stored copy through each 5xx but answers a cache-only read
  # with it re-encoded: the same project, not the bytes the server sent.
  def test_an_executor_that_reencodes_its_stored_copy_fails_error_keeps_stored
    storing = StoringExecutor.new(:keeps_what_the_origin_sent)
    reencoding = lambda do |request|
      storing.call(request).then do |response|
        Basecamp::Http.only_if_cached?(request.header("Cache-Control")) \
          ? response.with(body: JSON.generate(JSON.parse(response.body))) \
          : response
      end
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(reencoding, cases: %w[error-keeps-stored]) }
    stored = Basecamp::ExecutorConformance::STORED_BODY
    reencoded = JSON.generate(JSON.parse(stored))
    what = "Stored with body #{reencoded[0, 80].inspect} (#{reencoded.bytesize} bytes), " \
      "not the #{stored.bytesize} bytes the server sent"

    assert_equal [
      "the cache-only read after the first read came back as #{what}",
      "503: the cache-only read after it came back as #{what}, not the stored copy",
      "500: the cache-only read after it came back as #{what}, not the stored copy"
    ].join("; "), report["error-keeps-stored"].message
  end

  def test_a_case_outlasting_its_budget_fails_with_the_timeout
    report = with_loopback do
      Basecamp::ExecutorConformance \
        .run(SlowRetrying.new(StoringExecutor.new(:keeps_what_the_origin_sent)), cases: %w[error-keeps-stored],
          case_timeout: 0.5)
    end

    assert_equal 60, Basecamp::ExecutorConformance::DEFAULT_CASE_TIMEOUT
    assert_equal "did not finish within 0.5s", report["error-keeps-stored"].message
  end

  # The default executor keeps no store: it passes error-keeps-stored by
  # missing, each cache-only read reaching the server with only-if-cached
  # and answered 504.
  def test_the_default_executor_keeps_no_store_through_a_5xx
    executor = default_executor
    statuses = []
    recording = lambda do |request|
      executor.call(request).tap do |response|
        statuses << response.status if Basecamp::Http.only_if_cached?(request.header("Cache-Control"))
      end
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(recording, cases: %w[error-keeps-stored]) }

    assert report.passed?, report.to_s
    assert_equal [ 504, 504, 504 ], statuses
  end

  # --- review findings: wire behaviour on a real socket ----------------------

  def with_server
    with_loopback do
      server = Basecamp::ExecutorConformance::LoopbackServer.new
      begin
        yield server
      ensure
        server.stop
      end
    end
  end

  def loopback_http(server, hooks: nil)
    Basecamp::Http.new(config: Basecamp::Config.new(base_url: server.base_url, max_retries: 1, timeout: 5),
      token_provider: token_provider, hooks: hooks)
  end

  def test_a_streamed_json_body_is_sent_as_its_bytes_not_json_encoded
    with_server do |server|
      http = loopback_http(server)
      http.post_raw("/upload/io", body: StringIO.new('{"a":1}'), content_type: "application/json")
      reports = []
      progress = Basecamp::RequestBody.bytes('{"b":2}', content_type: "application/json",
        on_progress: ->(sent, _total) { reports << sent })
      http.post_raw("/upload/progress", body: progress, content_type: "application/json")

      assert_equal '{"a":1}', server.requests_for("/upload/io").first[:body]
      assert_equal '{"b":2}', server.requests_for("/upload/progress").first[:body]
      assert_equal 7, reports.last
    end
  end

  def test_an_io_body_is_sent_from_its_current_position
    with_server do |server|
      io = StringIO.new("abcdefghij")
      io.read(3)
      loopback_http(server).post_raw("/upload/pos", body: io, content_type: "application/octet-stream")

      sent = server.requests_for("/upload/pos").first
      assert_equal "defghij", sent[:body]
      assert_equal "7", sent[:headers]["content-length"]
    end
  end

  def test_the_default_executor_sends_the_request_headers_as_given_not_the_options_again
    with_server do |server|
      executor = Basecamp::DefaultExecutor.new(config: Basecamp::Config.new(base_url: server.base_url, timeout: 5),
        token_provider: token_provider)
      options = Basecamp::RequestOptions.new(headers: { "X-Choice" => "caller" })
      executor.call(Basecamp::ExecutorRequest.new(method: "GET", url: "#{server.base_url}/echo/m7",
        headers: { "Accept" => "application/json", "X-Choice" => "app" }, request_options: options))

      assert_equal "app", server.requests_for("/echo/m7").first[:headers]["x-choice"]
    end
  end

  def test_a_refused_configure_still_ends_the_request_for_the_hooks
    hooks = RecordingHooks.new
    with_server do |server|
      options = Basecamp::RequestOptions.new(configure: ->(req) { req.url("https://elsewhere.example/x") })
      http = loopback_http(server, hooks: hooks)
      assert_raises(Basecamp::UsageError) { http.get("/echo/m9", request_options: options) }
      assert_raises(Basecamp::UsageError) do
        http.post_raw("/upload/m9", body: "x", content_type: "text/plain", request_options: options)
      end
    end

    assert_equal [ :start, :end, :start, :end ], hooks.events.map(&:first)
    assert_equal [ "usage", "usage" ], hooks.events.select { |event| event.first == :end }.map(&:last)
  end

  def test_a_coerced_io_resends_from_where_it_stood
    io = StringIO.new("abcdefghij")
    io.read(3)
    body = Basecamp::RequestBody.coerce(io)

    assert_equal 7, body.length
    assert_equal "defghij", body.read_all
    assert_equal "defghij", body.read_all, "a resend seeks back to the starting position, not to 0"
  end

  # A pipe, socket or $stdin answers #pos with Errno::ESPIPE: it is sent from
  # where it stands, chunked, on both stacks.
  def pipe_of(bytes)
    reader, writer = IO.pipe
    writer.write(bytes)
    writer.close
    reader
  end

  def test_a_pipe_is_sent_on_the_default_stack
    with_server do |server|
      loopback_http(server).post_raw("/upload/pipe", body: pipe_of("abc"), content_type: "application/octet-stream")

      assert_equal "abc", server.requests_for("/upload/pipe").first[:body]
    end
  end

  def test_a_pipe_is_handed_to_an_app_executor
    sent = nil
    executor = FakeExecutor.new do |request|
      io = request.body.open
      sent = io.read
      reply(200, '{"attachable_sgid":"x"}')
    end
    account_on(executor).attachments.create(data: pipe_of("abc"), content_type: "application/octet-stream",
      name: "p.bin")

    assert_equal "abc", sent
  end

  def test_a_pipe_that_cannot_seek_back_refuses_a_resend_as_usage
    body = Basecamp::RequestBody.coerce(pipe_of("abc"))

    assert_nil body.length
    assert_equal "abc", body.read_all
    error = assert_raises(Basecamp::UsageError) { body.read_all }
    assert_match(/cannot be resent/, error.message)
  end

  def test_upload_data_that_is_not_bytes_or_an_io_is_usage_on_the_default_stack
    stub = stub_request(:post, %r{/attachments\.json})
    error = assert_raises(Basecamp::UsageError) do
      create_client.for_account(ACCOUNT_ID).attachments.create(data: 42, content_type: "application/octet-stream",
        name: "n.bin")
    end

    assert_match(/upload data must be/, error.message)
    assert_not_requested stub
  end

  def test_upload_download_passes_request_options_to_the_metadata_read
    executor = FakeExecutor.new do |request|
      if request.operation_id == "GetUpload"
        reply(200, { id: 1, filename: "f.txt", download_url: "#{BASE_URL}/#{ACCOUNT_ID}/blobs/a/download/f.txt" }.to_json)
      else
        reply(200, "bytes", { "Content-Type" => "text/plain" })
      end
    end
    options = Basecamp::RequestOptions.new(headers: { "X-Download" => "yes" })
    account_on(executor).uploads.download(upload_id: 1, request_options: options)

    read = executor.requests.find { |request| request.operation_id == "GetUpload" }
    assert_same options, read.request_options
    assert_equal "yes", read.header("X-Download")
  end

  # --- operation hooks fire once per call -----------------------------------

  class OperationCounter
    include Basecamp::Hooks

    attr_reader :events

    def initialize
      @events = []
    end

    def on_operation_start(info)
      @events << [ :start, info.operation ]
    end

    def on_operation_end(info, result)
      @events << [ :end, info.operation, result.error&.class ]
    end
  end

  OPERATION_CASES = %i[success http_error transport_error cancellation].freeze

  # Runs one call of +kind+ (:get or :list) and returns the operation events.
  def operation_events(account, hooks, kind)
    begin
      Timeout.timeout(0.5) { kind == :get ? account.projects.get(project_id: 1) : account.projects.list.to_a }
    rescue Exception # rubocop:disable Lint/RescueException -- every outcome, cancellation included
      nil
    end
    hooks.events
  end

  def assert_one_start_one_end(events, label)
    assert_equal 1, events.count { |event| event.first == :start }, "#{label}: on_operation_start #{events.inspect}"
    assert_equal 1, events.count { |event| event.first == :end }, "#{label}: on_operation_end #{events.inspect}"
  end

  def test_operation_hooks_fire_once_per_call_on_the_default_stack
    single = Basecamp::Config.new(base_url: BASE_URL, max_retries: 1, timeout: 5)
    OPERATION_CASES.product(%i[get list]).each do |outcome, kind|
      WebMock.reset!
      stub = stub_request(:get, %r{\A#{Regexp.escape(BASE_URL)}/#{ACCOUNT_ID}/projects})
      case outcome
      when :success then stub.to_return(status: 200, body: kind == :get ? "{}" : "[]")
      when :http_error then stub.to_return(status: 404, body: "{}")
      when :transport_error then stub.to_raise(Errno::ECONNREFUSED)
      when :cancellation then stub.to_return { sleep 3 && { status: 200, body: "{}" } }
      end
      hooks = OperationCounter.new
      account = Basecamp::Client.new(config: single, token_provider: token_provider, hooks: hooks).for_account(ACCOUNT_ID)

      assert_one_start_one_end(operation_events(account, hooks, kind), "default stack, #{kind}, #{outcome}")
    end
  end

  def test_operation_hooks_fire_once_per_call_on_an_app_executor
    OPERATION_CASES.product(%i[get list]).each do |outcome, kind|
      executor = FakeExecutor.new do
        case outcome
        when :success then reply(200, kind == :get ? "{}" : "[]")
        when :http_error then reply(404)
        when :transport_error then raise SocketError, "unreachable"
        when :cancellation then sleep 3
        end
      end
      hooks = OperationCounter.new

      assert_one_start_one_end(operation_events(account_on(executor, hooks: hooks), hooks, kind),
        "app executor, #{kind}, #{outcome}")
    end
  end

  # --- request hooks pair on cancellation; malformed replies --------------

  class RequestCounter
    include Basecamp::Hooks

    attr_reader :events

    def initialize
      @events = []
    end

    def on_request_start(info)
      @events << [ :start, info.method ]
    end

    def on_request_end(_info, result)
      @events << [ :end, result.error&.class ]
    end

    def on_operation_start(info)
      @events << [ :op_start, info.operation ]
    end

    def on_operation_end(_info, result)
      @events << [ :op_end, result.error&.class ]
    end
  end

  def cancel(seconds = 0.3)
    Timeout.timeout(seconds) { yield }
  rescue Timeout::Error
    nil
  end

  def assert_paired(events, label, kinds: %i[start end])
    kinds.each_slice(2) do |start, finish|
      assert_equal 1, events.count { |e| e.first == start }, "#{label}: #{start} in #{events.inspect}"
      assert_equal 1, events.count { |e| e.first == finish }, "#{label}: #{finish} in #{events.inspect}"
    end
  end

  def test_request_hooks_pair_on_cancellation_on_the_default_stack
    with_server do |server|
      [ :get, :post_raw ].each do |call|
        hooks = RequestCounter.new
        http = loopback_http(server, hooks: hooks)
        cancel do
          call == :get ? http.get("/hold") : http.post_raw("/hold", body: "x", content_type: "text/plain")
        end
        server.release_held
        assert_paired(hooks.events, "default stack #{call}")
      end
    end
  end

  def test_request_hooks_pair_on_cancellation_on_an_app_executor
    hooks = RequestCounter.new
    cancel { account_on(FakeExecutor.new { sleep 3 }, hooks: hooks).projects.get(project_id: 1) }

    assert_paired(hooks.events, "app executor", kinds: %i[start end op_start op_end])
  end

  def test_operation_hooks_end_once_on_a_cancelled_wrapped_walk_and_download
    hooks = RequestCounter.new
    cancel { account_on(FakeExecutor.new { sleep 3 }, hooks: hooks).reports.person_progress(person_id: 1) }
    assert_paired(hooks.events, "wrapped walk", kinds: %i[op_start op_end])

    hooks = RequestCounter.new
    cancel { account_on(FakeExecutor.new { sleep 3 }, hooks: hooks).download_url("#{BASE_URL}/#{ACCOUNT_ID}/blobs/a/download/f.pdf") }
    assert_paired(hooks.events, "download", kinds: %i[op_start op_end])
  end

  def test_a_malformed_executor_reply_is_a_usage_error_and_ends_the_request
    malformed = {
      "status 0" => reply(0), "status 100" => reply(100), "status 101" => reply(101),
      "status 103" => reply(103), "status 199" => reply(199), "status 600" => reply(600),
      "headers a String" => Basecamp::ExecutorResponse.new(status: 200, headers: "Content-Type: x", body: "{}")
    }
    malformed.each do |label, response|
      hooks = RequestCounter.new
      error = assert_raises(Basecamp::UsageError, label) do
        account_on(FakeExecutor.new { response }, hooks: hooks).projects.get(project_id: 1)
      end
      assert_match(/executor/, error.message, label)
      assert_equal [ [ :start, "GET" ], [ :end, Basecamp::UsageError ] ],
        hooks.events.reject { |e| e.first.to_s.start_with?("op_") }, label
    end
  end

  def test_request_options_values_are_a_frozen_copy
    values = { app: 1 }
    options = Basecamp::RequestOptions.new(values: values)
    values[:later] = 2

    assert_equal({ app: 1 }, options.values)
    assert_predicate options.values, :frozen?
    assert_predicate Basecamp::RequestOptions::EMPTY.values, :frozen?
  end

  class RotatingProvider
    include Basecamp::TokenProvider

    attr_reader :refreshes

    def initialize
      @token = "t1"
      @refreshes = 0
    end

    def access_token
      @token
    end

    def refreshable?
      true
    end

    def refresh
      @refreshes += 1
      @token = "t#{@refreshes + 1}"
      true
    end
  end

  def test_a_raw_upload_answered_401_refreshes_once_and_replays_with_the_new_token
    url = "#{BASE_URL}/#{ACCOUNT_ID}/attachments.json"
    stub_request(:post, url).with(headers: { "Authorization" => "Bearer t1" }).to_return(status: 401)
    stub_request(:post, url).with(headers: { "Authorization" => "Bearer t2" }, body: "defghij")
      .to_return(status: 201, body: "{}")
    provider = RotatingProvider.new
    io = StringIO.new("abcdefghij")
    io.read(3)

    response = Basecamp::Http.new(config: config, token_provider: provider)
      .post_raw("/#{ACCOUNT_ID}/attachments.json", body: io, content_type: "application/octet-stream")

    assert_equal 201, response.status
    assert_equal 1, provider.refreshes
    assert_requested :post, url, times: 2
  end

  def test_the_default_executor_reports_no_progress_for_a_request_it_refuses
    reports = []
    body = Basecamp::RequestBody.bytes('{"a":1}', content_type: "application/json",
      on_progress: ->(sent, _total) { reports << sent })
    request = Basecamp::ExecutorRequest.new(method: "POST", url: "https://elsewhere.example/x.json",
      headers: { "Content-Type" => "application/json" }, body: body)

    assert_raises(Basecamp::UsageError) { Basecamp::DefaultExecutor.new(config: config, token_provider: token_provider).call(request) }
    assert_empty reports, "on_progress fired for bytes that were never sent"
  end

  def test_only_if_cached_reads_a_header_that_is_not_valid_utf8
    value = (+"\xff, only-if-cached").force_encoding(Encoding::UTF_8)

    assert Basecamp::Http.only_if_cached?(value)
    assert_not Basecamp::Http.only_if_cached?((+"\xff, no-cache").force_encoding(Encoding::UTF_8))
  end

  def test_an_executor_that_retries_a_cache_only_miss_fails_conformance
    inner = default_executor
    retrying = lambda do |request|
      response = inner.call(request)
      response.status == 504 && request.url.end_with?("/fresh/direct") ? inner.call(request) : response
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(retrying, cases: %w[cache-miss]) }

    assert_not report.passed?
    assert_match(%r{/fresh/direct reached the server 2 times}, report["cache-miss"].message)
  end

  def test_an_unknown_length_stream_arrives_whole_on_a_real_socket
    data = Random.new(7).bytes(200_000)
    report = nil
    received = with_loopback do
      server = Basecamp::ExecutorConformance::LoopbackServer.new
      begin
        executor = default_executor
        # An IO with no size, as a pipe or socket is: nothing can measure it up front.
        body = Basecamp::RequestBody.stream(content_type: "application/octet-stream") { SizelessReader.new(data) }
        request = Basecamp::ExecutorRequest.new(method: "POST", url: "#{server.base_url}/upload/unknown",
          headers: { "Content-Type" => "application/octet-stream" }, body: body)
        report = executor.call(request)
        server.requests_for("/upload/unknown")
      ensure
        server.stop
      end
    end

    assert_equal 200, report.status
    assert_equal 1, received.size
    assert_equal "chunked", received.first[:headers]["transfer-encoding"], received.first[:headers].inspect
    assert_equal data, received.first[:body]
  end

  def test_a_bare_io_upload_arrives_whole_without_an_executor
    data = Random.new(8).bytes(100_000)
    received = with_loopback do
      server = Basecamp::ExecutorConformance::LoopbackServer.new
      begin
        client = Basecamp::Client.new(config: Basecamp::Config.new(base_url: server.base_url),
          token_provider: token_provider)
        client.for_account("1").attachments.create(data: StringIO.new(data), content_type: "image/png", name: "a.png")
        server.requests_for("/attachments.json")
      ensure
        server.stop
      end
    end

    assert_equal 1, received.size
    assert_equal data, received.first[:body]
    assert_equal "Bearer #{ACCESS_TOKEN}", received.first[:headers]["authorization"]
  end

  # An executor on bare Net::HTTP, independent of the SDK's Faraday stack.
  # +extra_user_agent+ makes it the broken one: it appends a second
  # User-Agent where it should set the request's.
  class NetHttpExecutor
    def initialize(extra_user_agent: false, app_user_agent: nil, reports_progress: true, declares_progress: false,
      read_timeout: nil)
      @read_timeout = read_timeout
      @extra_user_agent = extra_user_agent
      @app_user_agent = app_user_agent
      @reports_progress = reports_progress
      @declares_progress = declares_progress
    end

    def supports_upload_progress?
      @declares_progress
    end

    def call(request)
      stream = nil
      uri = URI(request.url)
      wire = Net::HTTPGenericRequest.new(request.method, !request.body.nil?, true, uri.request_uri)
      request.headers.each { |name, value| wire[name] = value }
      wire.add_field("User-Agent", "app-stack/1.0") if @extra_user_agent
      wire["User-Agent"] = "#{@app_user_agent} #{request.header("User-Agent")}" if @app_user_agent
      stream = attach_body(wire, request.body)
      # Net::HTTP resends an idempotent request once after a read timeout.
      options = @read_timeout ? { read_timeout: @read_timeout, max_retries: 0 } : {}
      response = Net::HTTP.start(uri.host, uri.port, **options) { |http| http.request(wire) }
      Basecamp::ExecutorResponse.new(status: response.code.to_i, headers: response.to_hash.transform_values(&:first),
        body: response.body.to_s, url: request.url)
    ensure
      stream.close if stream.respond_to?(:close)
    end

    private

    def attach_body(wire, body)
      if body.nil?
        nil
      elsif body.bytes? && body.on_progress.nil?
        wire.body = body.data
        nil
      else
        io = body.open
        sent = 0
        reports = @reports_progress
        reader = Object.new
        reader.define_singleton_method(:read) do |len = nil, buf = nil|
          chunk = io.read(len, buf)
          sent += chunk.bytesize if chunk
          body.on_progress&.call(sent, body.length) if reports
          chunk
        end
        wire.body_stream = reader
        body.length ? wire.content_length = body.length : wire["Transfer-Encoding"] = "chunked"
        io
      end
    end
  end

  def test_an_independent_net_http_executor_passes_executor_conformance
    report = with_loopback { Basecamp::ExecutorConformance.run(NetHttpExecutor.new) }

    assert report.passed?, report.to_s
  end

  def test_an_executor_that_replaces_the_user_agent_with_its_own_passes_sends_as_given
    executor = NetHttpExecutor.new(app_user_agent: "BC3 Ruby/5.0")
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[sends-as-given]) }

    assert report.passed?, report.to_s
  end

  def test_upload_progress_is_checked_only_for_an_executor_that_declares_it
    silent = NetHttpExecutor.new(reports_progress: false)
    report = with_loopback { Basecamp::ExecutorConformance.run(silent, cases: %w[streaming-body]) }
    assert report.passed?, report.to_s

    claims = NetHttpExecutor.new(reports_progress: false, declares_progress: true)
    report = with_loopback { Basecamp::ExecutorConformance.run(claims, cases: %w[streaming-body]) }
    assert_not report.passed?
    assert_match(/never called on_progress/, report["streaming-body"].message)
  end

  def test_a_wrapped_default_executor_retries_download_hop_one_by_the_download_set
    hop1 = "#{BASE_URL}/#{ACCOUNT_ID}/blobs/abc/download/f.pdf"
    stub_request(:get, hop1).to_return(status: 500, body: "{}")
    inner = Basecamp::DefaultExecutor.new(config: Basecamp::Config.new(base_url: BASE_URL, max_retries: 3, base_delay: 0.001),
      token_provider: token_provider)
    seen = []
    wrapper = ->(request) { seen << request; inner.call(request) }

    assert_raises(Basecamp::ApiError) { account_on(wrapper).download_url(hop1) }
    assert_requested :get, hop1, times: 1
    assert_equal [ 429, 502, 503, 504 ], seen.first.retry_policy.retry_on.sort

    WebMock.reset!
    signed = "https://storage.example.com/f.pdf?sig=x"
    stub_request(:get, hop1).to_return({ status: 503, body: "" }, { status: 302, headers: { "Location" => signed } })
    stub_request(:get, signed).to_return(status: 200, body: "PDF")

    assert_equal "PDF", account_on(wrapper).download_url(hop1).body
    assert_requested :get, hop1, times: 2
  end

  def test_the_default_executor_honours_the_whole_retry_policy_it_is_handed
    url = "#{BASE_URL}/#{ACCOUNT_ID}/projects/1.json"
    fast = Basecamp::Config.new(base_url: BASE_URL, max_retries: 3, base_delay: 0.001)
    inner = Basecamp::DefaultExecutor.new(config: fast, token_provider: token_provider)
    narrowed = lambda do |change|
      ->(request) { inner.call(request.with(retry_policy: request.retry_policy.with(**change))) }
    end
    sent = lambda do |executor|
      WebMock.reset!
      stub_request(:get, url).to_return(status: 503, body: "")
      assert_raises(Basecamp::ApiError) { account_on(executor).projects.get(project_id: 1) }
      WebMock::RequestRegistry.instance.times_executed(WebMock::RequestPattern.new(:get, url))
    end

    assert_equal 1, sent.call(narrowed.call(max_attempts: 1)), "a capped policy"
    assert_equal 1, sent.call(narrowed.call(retry_on: [ 429 ])), "a narrowed set"
    assert_equal 3, sent.call(->(request) { inner.call(request) }), "the policy as the SDK built it"

    slow = Basecamp::DefaultExecutor.new(config: Basecamp::Config.new(base_url: BASE_URL, max_retries: 3,
      base_delay: 3.0, max_jitter: 0), token_provider: token_provider)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    quick = ->(request) { slow.call(request.with(retry_policy: request.retry_policy.with(base_delay_ms: 1, backoff: "constant"))) }

    assert_equal 3, sent.call(quick), "a wrapper's delay and backoff"
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 2.0

    WebMock.reset!
    stub_request(:get, url).to_return(status: 503, body: "")
    hand_built = Basecamp::ExecutorRequest.new(method: "GET", url: url, operation_id: "GetProject", idempotent: true,
      headers: { "Accept" => "application/json" })

    assert_equal 503, inner.call(hand_built).status
    assert_requested :get, url, times: 3
  end

  def test_upload_progress_capability
    assert Basecamp::DefaultExecutor.new(config: config, token_provider: token_provider).supports_upload_progress?
    assert create_client.supports_upload_progress?, "the default stack reports progress"
    assert_not account_on(FakeExecutor.new).supports_upload_progress?, "undeclared means false"
    assert account_on(NetHttpExecutor.new(declares_progress: true)).supports_upload_progress?
    assert_not Basecamp::Executor.supports_upload_progress?(->(_request) { })
  end

  def test_an_executor_that_appends_a_second_user_agent_fails_conformance
    report = with_loopback do
      Basecamp::ExecutorConformance.run(NetHttpExecutor.new(extra_user_agent: true), cases: %w[sends-as-given])
    end

    assert_not report.passed?
    assert_match(/User-Agent as .*app-stack.*expected exactly once/, report["sends-as-given"].message)
  end

  # Sends through NetHttpExecutor, adding If-None-Match from what it stored.
  # resolve: answers a 304 with the stored 200, as SPEC §13 asks; without
  # it, hands the raw 304 back. flag: marks that stored 200 not_modified,
  # and keeps the URL of each response it marked.
  class RevalidatingExecutor
    attr_reader :validated, :flagged

    def initialize(resolve:, flag: false)
      @resolve = resolve
      @flag = flag
      @wire = NetHttpExecutor.new
      @stored = {}
      @validated = 0
      @flagged = []
    end

    def call(request)
      stored = request.method == "GET" ? @stored[request.url] : nil
      etag = stored&.headers&.find { |name, _| name.casecmp?("ETag") }&.last
      sent = etag ? request.with(headers: request.headers.merge("If-None-Match" => etag)) : request
      response = @wire.call(sent)
      @validated += 1 if response.status == 304
      @stored[request.url] = response if response.status == 200 && request.method == "GET"
      response.status == 304 && @resolve && stored ? resolved(stored, request) : response
    end

    private

    def resolved(stored, request)
      @flagged << request.url if @flag
      @flag ? stored.with(not_modified: true) : stored
    end
  end

  def test_revalidation_passes_without_validators_and_with_a_resolving_cache
    [ default_executor, NetHttpExecutor.new, RevalidatingExecutor.new(resolve: true) ].each do |executor|
      report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[revalidation]) }
      assert report.passed?, "#{executor.class}: #{report}"
    end
  end

  def test_a_resolving_cache_really_revalidates
    executor = RevalidatingExecutor.new(resolve: true)
    with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[revalidation]) }

    # The second client read, and the second execute of the direct probe.
    assert_equal 2, executor.validated, "each second read should have been a 304 the executor resolved"
  end

  def test_an_executor_handing_back_a_raw_304_fails_revalidation
    report = with_loopback do
      Basecamp::ExecutorConformance.run(RevalidatingExecutor.new(resolve: false), cases: %w[revalidation])
    end

    assert_not report.passed?
    assert_match(/read 2 .*api_error/, report["revalidation"].message)
  end

  # --- revalidated responses (SPEC §13 "Revalidated responses") ------------

  def test_an_executor_response_is_not_modified_only_when_it_says_so
    assert_equal false, reply(200).not_modified
    assert_equal false, Basecamp::ExecutorResponse.new(200, {}, "{}", nil).not_modified
    assert_equal true, Basecamp::ExecutorResponse.new(status: 200, not_modified: true).not_modified
    assert_equal true, reply(200).with(not_modified: true).not_modified
  end

  # Records each request's from_cache.
  class FromCacheHooks
    include Basecamp::Hooks

    attr_reader :from_cache

    def initialize
      @from_cache = []
    end

    def on_request_end(_info, result)
      @from_cache << result.from_cache
    end
  end

  def test_a_flagged_get_answered_2xx_reaches_the_hooks_as_from_cache
    hooks = FromCacheHooks.new
    flagged = FakeExecutor.new { |_| Basecamp::ExecutorResponse.new(status: 200, body: "{}", not_modified: true) }
    account_on(flagged, hooks: hooks).projects.get(project_id: 1)
    account_on(FakeExecutor.new, hooks: hooks).projects.get(project_id: 1)

    assert_equal [ true, false ], hooks.from_cache
  end

  def test_the_flag_is_ignored_off_a_get_or_off_a_2xx
    hooks = FromCacheHooks.new
    flagged_200 = FakeExecutor.new { |_| Basecamp::ExecutorResponse.new(status: 200, body: "{}", not_modified: true) }
    account_on(flagged_200, hooks: hooks).projects.update(project_id: 1, name: "Renamed")
    flagged_304 = FakeExecutor.new { |_| Basecamp::ExecutorResponse.new(status: 304, body: "", not_modified: true) }
    error = assert_raises(Basecamp::Error) { account_on(flagged_304, hooks: hooks).projects.get(project_id: 1) }

    assert_equal Basecamp::ErrorCode::API, error.code
    assert_equal [ false, false ], hooks.from_cache
  end

  def test_a_duck_typed_reply_without_the_flag_is_not_from_cache
    hooks = FromCacheHooks.new
    duck = Struct.new(:status, :headers, :body)
    account_on(FakeExecutor.new { |_| duck.new(200, {}, "{}") }, hooks: hooks).projects.get(project_id: 1)

    assert_equal [ false ], hooks.from_cache
  end

  def test_the_default_executor_keeps_no_store_and_never_flags
    executor = default_executor
    flagged = 0
    counting = ->(request) { executor.call(request).tap { |r| flagged += 1 if r.not_modified } }
    report = with_loopback { Basecamp::ExecutorConformance.run(counting, cases: %w[revalidation]) }

    assert report.passed?, report.to_s
    assert_equal 0, flagged
  end

  def test_an_executor_that_flags_its_revalidations_passes_and_flags_the_probe
    executor = RevalidatingExecutor.new(resolve: true, flag: true)
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[revalidation]) }

    assert report.passed?, report.to_s
    assert_equal 2, executor.flagged.size, "the second client read and the second probe should both be flagged"
    assert_match(%r{/projects/#{Basecamp::ExecutorConformance::PROBED_ID}\.json\z}, executor.flagged.last)
  end

  def test_an_executor_that_flags_a_fresh_200_fails_revalidation
    wire = NetHttpExecutor.new
    lying = ->(request) { wire.call(request).then { |r| r.status == 200 ? r.with(not_modified: true) : r } }
    report = with_loopback { Basecamp::ExecutorConformance.run(lying, cases: %w[revalidation]) }

    assert_not report.passed?
    assert_match(/probe 1 .*If-None-Match/, report["revalidation"].message)
  end

  def test_an_executor_that_flags_an_answer_it_never_asked_the_origin_for_fails_revalidation
    wire = NetHttpExecutor.new
    stored = {}
    cache_only = lambda do |request|
      if stored[request.url]
        stored[request.url].with(not_modified: true)
      else
        wire.call(request).tap { |r| stored[request.url] = r if r.status == 200 }
      end
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(cache_only, cases: %w[revalidation]) }

    assert_not report.passed?
    assert_match(/probe 2 .*no request/, report["revalidation"].message)
  end

  def test_an_executor_that_flags_a_304_with_another_body_fails_revalidation
    inner = RevalidatingExecutor.new(resolve: true, flag: true)
    changed = lambda do |request|
      probed = request.url.include?("/projects/#{Basecamp::ExecutorConformance::PROBED_ID}")
      inner.call(request).then { |r| r.not_modified && probed ? r.with(body: %({"name":"Changed"})) : r }
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(changed, cases: %w[revalidation]) }

    assert_not report.passed?
    assert_match(/probe 2 .*expected the stored 200/, report["revalidation"].message)
  end

  # --- fresh-after-store (SPEC §13 "Reads that carry Fresh-After") ----------

  FAS_STEP5_STALE = "step 5: the cache-only read answered version 1, not version 2: a GET carrying Fresh-After " \
    "has its 2xx stored like any other (a store that steps aside for it keeps the body from before the write)"
  FAS_STEP5_CLAIMS = "step 5: the cache-only read carried Freshness: fresh and Fresh-After: " \
    "v1.conformance-fas-read: a store keeps neither response header"

  def test_fresh_after_store_runs_after_read_your_writes_before_late_304
    cases = Basecamp::ExecutorConformance::CASES
    assert_equal %w[read-your-writes fresh-after-store cancellation late-304], cases[cases.index("read-your-writes"), 4]
  end

  # The default executor keeps no store: steps 3 and 5 miss, and steps 4 and
  # 6 reach the server, carrying no validator.
  def test_the_default_executor_passes_fresh_after_store_storing_nothing
    executor = default_executor
    sent = []
    recording = lambda do |request|
      sent << [ request.header("Cache-Control"), request.header("Fresh-After") ]
      executor.call(request)
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(recording, cases: %w[fresh-after-store]) }

    assert report.passed?, report.to_s
    token = Basecamp::ExecutorConformance::FAS_TOKEN
    assert_equal [ [ nil, nil ], [ "no-cache", nil ], [ "only-if-cached", nil ], [ "no-cache", token ],
      [ "only-if-cached", nil ], [ "no-cache", token ] ], sent
  end

  # Validating, step 2 and step 6 are each answered 304 from the store; not
  # validating, every network read is a 200. Both store step 4's 200.
  def test_a_store_that_treats_a_fresh_after_read_as_network_only_passes_fresh_after_store
    validating = StoringExecutor.new(:keeps_what_the_origin_sent, validates: true)
    plain = StoringExecutor.new(:keeps_what_the_origin_sent)
    reports = with_loopback do
      [ validating, plain ].map { |executor| Basecamp::ExecutorConformance.run(executor, cases: %w[fresh-after-store]) }
    end

    reports.each { |report| assert report.passed?, report.to_s }
    assert_equal 2, validating.revalidated, "step 2's and step 6's 304s reached the store"
    path = Basecamp::ExecutorConformance::FAS_PATH
    assert_equal 2, validating.store_answers(path), "the cache-only reads, steps 3 and 5, came from the store"
    assert_equal 2, plain.store_answers(path)
  end

  # The bc3-ios allowlist: a GET carrying Fresh-After skips the store.
  def test_a_store_that_steps_aside_for_a_fresh_after_read_fails_fresh_after_store
    validating, plain = [ true, false ].map do |validates|
      StoringExecutor.new(:keeps_what_the_origin_sent, validates: validates, fresh_after: :steps_aside)
    end
    reports = with_loopback do
      [ validating, plain ].map { |executor| Basecamp::ExecutorConformance.run(executor, cases: %w[fresh-after-store]) }
    end

    reports.each { |report| assert_equal [ "fresh-after-store" ], report.failures.map(&:name) }
    assert_equal [
      "step 4: the GET carrying Fresh-After reached the server with If-None-Match nil, not \"fas-1\": a store " \
      "sends the validators it would for that URL, rather than stepping aside",
      FAS_STEP5_STALE,
      "step 6: the GET carrying Fresh-After reached the server with If-None-Match nil, not \"fas-2\": a store " \
      "sends the validators it would for that URL, rather than stepping aside"
    ].join("; "), reports.first["fresh-after-store"].message
    assert_equal FAS_STEP5_STALE, reports.last["fresh-after-store"].message
  end

  def test_a_store_that_keeps_freshness_claims_fails_fresh_after_store
    validating, plain = [ true, false ].map do |validates|
      StoringExecutor.new(:keeps_what_the_origin_sent, validates: validates, keeps_claims: true)
    end
    reports = with_loopback do
      [ validating, plain ].map { |executor| Basecamp::ExecutorConformance.run(executor, cases: %w[fresh-after-store]) }
    end

    reports.each { |report| assert_equal [ "fresh-after-store" ], report.failures.map(&:name) }
    assert_equal [
      FAS_STEP5_CLAIMS,
      "step 6: the answer to a bare 304 carried Freshness: fresh and Fresh-After: v1.conformance-fas-read: a 304 " \
      "answered from the store carries the 304's own, never the stored response's"
    ].join("; "), reports.first["fresh-after-store"].message
    assert_equal FAS_STEP5_CLAIMS, reports.last["fresh-after-store"].message
  end

  def test_a_store_that_strips_the_claims_from_the_answer_it_returns_fails_fresh_after_store
    executor = StoringExecutor.new(:keeps_what_the_origin_sent, validates: true, strips_answer: true)
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[fresh-after-store]) }

    assert_equal [ "fresh-after-store" ], report.failures.map(&:name)
    assert_equal "step 4: the server's 200 came back carrying neither claim, not Freshness: fresh and Fresh-After: " \
      "v1.conformance-fas-read: a store keeps neither, but returns the 200 as received", report["fresh-after-store"].message
  end

  def test_a_conforming_store_passes_every_case_but_the_stale_read_it_stores
    assert_equal %w[read-your-writes], full_suite_failures(StoringExecutor.new(:keeps_what_the_origin_sent)),
      "the conforming store fails read-your-writes alone: it stores the stale, no-store read by design"
  end

  def test_a_store_that_answers_a_fresh_after_read_from_a_fresh_entry_fails_fresh_after_store
    executor = StoringExecutor.new(:keeps_what_the_origin_sent, fresh_after: :answers_from_store)
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[fresh-after-store]) }

    assert_equal [ "fresh-after-store" ], report.failures.map(&:name)
    assert_equal [
      "step 4: the GET carrying Fresh-After never reached the server (a store's copy predates the write; a GET " \
      "carrying Fresh-After is not answered from storage)",
      "step 4: the GET carrying Fresh-After gave a 200 response with version 1, not the server's 200 with version 2",
      FAS_STEP5_STALE,
      "step 6: the GET carrying Fresh-After never reached the server (a GET carrying no-cache goes to the origin)",
      "step 6: the GET carrying Fresh-After and no-cache gave a 200 response with version 1, not version 2"
    ].join("; "), report["fresh-after-store"].message
  end

  # --- late-304 (SPEC §13 "Page walks", §17 step 2) -------------------------

  LATE_304_FAILURE = "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered " \
    "version 1, not version 2"

  def test_late_304_runs_after_cancellation_before_errors_pass_through
    assert_equal %w[cancellation late-304 errors-pass-through], Basecamp::ExecutorConformance::CASES.last(3)
  end

  def test_a_store_that_refreshes_only_the_entry_its_304_validated_passes_late_304
    executor = StoringExecutor.new(:keeps_what_the_origin_sent, validates: true)
    sent = Queue.new
    recording = lambda do |request|
      sent << request.header("Cache-Control")
      executor.call(request)
    end
    report = with_loopback { Basecamp::ExecutorConformance.run(recording, cases: %w[late-304]) }

    assert report.passed?, report.to_s
    assert_equal 1, executor.revalidated, "read A's held 304 reached the store"
    # First read, cache-only, A, B (sent only once A was held), cache-only
    # with version 2 stored, cache-only after A's late 304.
    assert_equal [ nil, "only-if-cached", "no-cache", "no-cache", "only-if-cached", "only-if-cached" ],
      Array.new(sent.size) { sent.pop }
  end

  def test_a_store_that_writes_a_late_304s_refresh_over_the_newer_entry_fails_late_304
    executor = StoringExecutor.new(:keeps_what_the_origin_sent, validates: true, late_304_unconditional: true)
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[late-304]) }

    assert_equal [ "late-304" ], report.failures.map(&:name)
    assert_equal LATE_304_FAILURE, report["late-304"].message
    assert_equal 1, executor.revalidated
  end

  # A gives up (a 1 s read timeout) while B waits behind it on the one
  # connection; B then stores version 2 before the release, but no 304 ever
  # reaches A. Even the knob that writes a late 304 back passes.
  def test_an_executor_whose_held_read_times_out_before_the_release_passes_late_304
    executor = StoringExecutor.new(:keeps_what_the_origin_sent, validates: true, late_304_unconditional: true,
      wire: NetHttpExecutor.new(read_timeout: 1))
    connection = Mutex.new
    one_at_a_time = ->(request) { connection.synchronize { executor.call(request) } }
    report = with_loopback { Basecamp::ExecutorConformance.run(one_at_a_time, cases: %w[late-304]) }

    assert report.passed?, report.to_s
    assert_equal 0, executor.revalidated
  end

  def test_a_store_that_sends_no_validators_passes_late_304
    executor = StoringExecutor.new(:keeps_what_the_origin_sent)
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[late-304]) }

    assert report.passed?, report.to_s
    assert_equal 0, executor.revalidated
    assert_equal 1, executor.store_answers(Basecamp::ExecutorConformance::LATE_PATH),
      "only the cache-only read came from the store; read A, network-only, went out without a validator"
  end

  # The default executor keeps no store: the cache-only read after the
  # first read misses, so read A is never sent.
  def test_the_default_executor_passes_late_304_storing_nothing
    executor = default_executor
    sent = []
    recording = ->(request) { executor.call(request).tap { sent << request.header("Cache-Control") } }
    report = with_loopback { Basecamp::ExecutorConformance.run(recording, cases: %w[late-304]) }

    assert report.passed?, report.to_s
    assert_equal [ nil, "only-if-cached" ], sent
  end

  def test_late_304_fails_when_read_a_never_comes_back
    report = with_loopback do
      executor = StoringExecutor.new(:keeps_what_the_origin_sent)
      # Read A, the first network-only read, never returns.
      stuck = lambda do |request|
        sleep if request.header("Cache-Control") == "no-cache"
        executor.call(request)
      end
      Basecamp::ExecutorConformance.run(stuck, cases: %w[late-304], case_timeout: 15)
    end

    assert_equal "outside a walk: read A neither reached the server nor came back within 5s",
      report["late-304"].message
  end

  def test_errors_pass_through_runs_after_late_304_and_never_calls_the_apps_executor
    assert_equal %w[late-304 errors-pass-through], Basecamp::ExecutorConformance::CASES.last(2)
    executor = FakeExecutor.new
    report = with_loopback { Basecamp::ExecutorConformance.run(executor, cases: %w[errors-pass-through]) }

    assert report.passed?, report.to_s
    assert_empty executor.requests
  end

  def test_unknown_conformance_cases_are_refused
    assert_raises(Basecamp::UsageError) { Basecamp::ExecutorConformance.run(default_executor, cases: %w[nope]) }
  end
end
