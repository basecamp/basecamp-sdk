# frozen_string_literal: true

require "test_helper"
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
    assert_equal "#{BASE_URL}/#{ACCOUNT_ID}/projects/42", request.url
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

  def test_a_raised_error_is_executed_once_and_maps_to_network
    boom = IOError.new("socket closed")
    executor = FakeExecutor.new { raise boom }
    error = assert_raises(Basecamp::NetworkError) { account_on(executor).projects.get(project_id: 1) }

    assert_equal 1, executor.requests.size
    assert_same boom, error.cause
    assert error.retryable?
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

  def test_merge_safe_update_passes_options_to_the_read_and_the_write
    todo = { "id" => 1, "content" => "Old", "description" => "", "assignees" => [],
             "completion_subscribers" => [], "due_on" => nil, "starts_on" => nil }
    executor = FakeExecutor.new { |request| reply(200, JSON.generate(todo)) if request }
    options = Basecamp::RequestOptions.new(headers: { "X-Composite" => "yes" })
    account_on(executor).todos.update(todo_id: 1, content: "New", request_options: options)

    assert_equal %w[GetTodo ReplaceTodo], executor.requests.map(&:operation_id)
    assert(executor.requests.all? { |r| r.request_options.equal?(options) && r.header("X-Composite") == "yes" })
  end

  def test_each_composite_passes_options_to_each_constituent_request
    options = Basecamp::RequestOptions.new(headers: { "X-Composite" => "yes" })
    bodies = {
      "GetTodolistOrGroup" => { "name" => "List", "description" => "" },
      "GetDocument" => { "title" => "Doc", "content" => "" },
      "GetScheduleEntry" => { "summary" => "Meet", "starts_at" => "2026-01-01T00:00:00Z",
                              "ends_at" => "2026-01-01T01:00:00Z", "description" => "", "all_day" => false,
                              "participants" => [] },
      "GetPerson" => { "id" => 9, "attachable_sgid" => person_sgid(9), "name" => "Nine" },
      "GetComment" => { "id" => 5, "bucket" => { "id" => 3 }, "content" => "" }
    }
    executor = FakeExecutor.new { |request| reply(200, JSON.generate(bodies.fetch(request.operation_id, {}))) }
    account = account_on(executor)

    account.todolists.update(id: 1, name: "New", request_options: options)
    account.documents.edit(document_id: 1, request_options: options) { |doc| doc.title = "New" }
    account.schedules.update_entry(entry_id: 1, summary: "New", request_options: options)
    account.cards.update(card_id: 1, title: "New", request_options: options)
    account.comments.create_with_mentions(recording_id: 1, content: "Hi", person_ids: [ 9 ],
      request_options: options)
    account.recordings.summarize(bucket_id: 3, recording_id: 5, recording_type: "Comment", request_options: options)

    assert_equal %w[
      GetTodolistOrGroup UpdateTodolistOrGroup GetDocument ReplaceDocument GetScheduleEntry ReplaceScheduleEntry
      UpdateCard GetPerson CreateComment GetComment
    ], executor.requests.map(&:operation_id)
    assert(executor.requests.all? { |r| r.request_options.equal?(options) })
  end

  def test_chat_line_summary_passes_options_to_the_discovery_reads
    options = Basecamp::RequestOptions.new(headers: { "X-Composite" => "yes" })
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
    assert(executor.requests.all? { |r| r.request_options.equal?(options) })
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

  def with_loopback
    WebMock.disable_net_connect!(allow_localhost: true)
    yield
  ensure
    WebMock.disable_net_connect!
  end

  def default_executor
    Basecamp::DefaultExecutor.new(config: Basecamp::Config.new(base_url: "http://127.0.0.1", max_retries: 1, timeout: 5),
      token_provider: token_provider)
  end

  def test_the_default_executor_passes_executor_conformance
    report = with_loopback { Basecamp::ExecutorConformance.run(default_executor) }

    assert report.passed?, report.to_s
    assert_equal Basecamp::ExecutorConformance::CASES, report.results.map(&:name)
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

  def test_unknown_conformance_cases_are_refused
    assert_raises(Basecamp::UsageError) { Basecamp::ExecutorConformance.run(default_executor, cases: %w[nope]) }
  end
end
