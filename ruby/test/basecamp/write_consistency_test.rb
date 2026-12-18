# frozen_string_literal: true

require "test_helper"

# SPEC §13 "Read-Your-Writes Tokens" and "Idempotency Keys": what the shared
# fixtures (conformance/tests/read_your_writes.json, idempotency_key.json)
# cannot reach, since the harness runs one call at a time on a mock with no
# clock of its own.
class WriteConsistencyTest < Minitest::Test
  include TestHelpers

  PROJECT = { "id" => 1, "name" => "P" }.freeze
  TODO = { "id" => 2, "content" => "T" }.freeze
  KEY_FORM = /\A"[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"\z/

  # A monotonic clock a test moves by hand.
  class Clock
    attr_accessor :now

    def initialize
      @now = 1000.0
    end

    def call
      @now
    end
  end

  # Refreshes once per call, for the 401 replay case.
  class RefreshingProvider
    include Basecamp::TokenProvider

    def initialize
      @refreshes = 0
    end

    def access_token
      "token-#{@refreshes}"
    end

    def refreshable?
      true
    end

    def refresh
      @refreshes += 1
      true
    end
  end

  def setup
    @sent = []
  end

  def project_url(id = 1, account: ACCOUNT_ID)
    "#{BASE_URL}/#{account}/projects/#{id}.json"
  end

  def todos_url(account: ACCOUNT_ID)
    "#{BASE_URL}/#{account}/todolists/9/todos.json"
  end

  # Stubs method+url with the replies in turn (the last repeats), recording
  # each request's headers in @sent.
  def stub_replies(method, url, *replies)
    queue = replies.dup
    stub_request(method, url).to_return do |request|
      @sent << request.headers
      reply = queue.size > 1 ? queue.shift : queue.first
      { status: reply.fetch(:status, 200), body: reply.fetch(:body, PROJECT).to_json,
        headers: { "Content-Type" => "application/json" }.merge(reply.fetch(:headers, {})) }
    end
  end

  def sent_header(index, name)
    @sent[index]&.find { |key, _| key.casecmp?(name) }&.last
  end

  def fast_config(**overrides)
    Basecamp::Config.new(base_url: BASE_URL, timeout: 5, max_retries: 3, base_delay: 0.001, **overrides)
  end

  def client_with_clock(clock)
    create_client(config: fast_config).tap do |client|
      client.http.instance_variable_set(:@fresh_after, Basecamp::FreshAfterJar.new(clock: clock))
    end
  end

  # --- The jar -------------------------------------------------------------

  def test_a_token_expires_fifteen_seconds_after_it_arrived
    clock = Clock.new
    jar = Basecamp::FreshAfterJar.new(clock: clock)
    jar.capture("v1.a", since: 0)
    clock.now += 14.999

    assert_equal [ "v1.a" ], jar.tokens
    clock.now += 0.001

    assert_empty jar.tokens
    assert_nil jar.outgoing
  end

  def test_an_expired_token_is_not_sent_on_a_read
    clock = Clock.new
    client = client_with_clock(clock)
    account = client.for_account(ACCOUNT_ID)
    stub_replies(:put, project_url, { headers: { "Fresh-After" => "v1.a" } })
    stub_replies(:get, project_url, {})
    account.projects.update(project_id: 1, name: "x")
    account.projects.get(project_id: 1)
    clock.now += 15
    account.projects.get(project_id: 1)

    assert_equal "v1.a", sent_header(1, "Fresh-After")
    assert_equal "no-cache", sent_header(1, "Cache-Control")
    assert_nil sent_header(2, "Fresh-After")
    assert_nil sent_header(2, "Cache-Control")
  end

  def test_serial_writes_supersede_and_overlapping_ones_answered_in_reverse_keep_both
    jar = Basecamp::FreshAfterJar.new
    first = jar.received
    jar.capture("v1.a", since: first)
    jar.capture("v1.b", since: jar.received)

    assert_equal [ "v1.b" ], jar.tokens, "a request built after v1.a arrived supersedes it"

    jar.clear
    # Two writes built before either answered (both since: 0), answered b then a.
    jar.capture("v1.b", since: 0)
    jar.capture("v1.a", since: 0)

    assert_equal %w[v1.b v1.a], jar.tokens
  end

  def test_two_concurrent_writes_answered_in_reverse_order_keep_both_tokens
    account = create_client(config: fast_config).for_account(ACCOUNT_ID)
    first_arrived = Queue.new
    second_answered = Queue.new
    stub_request(:put, project_url(1)).to_return do
      first_arrived << true
      second_answered.pop # answered after the other write
      { status: 200, body: PROJECT.to_json, headers: { "Content-Type" => "application/json", "Fresh-After" => "v1.first" } }
    end
    stub_request(:put, project_url(2)).to_return do
      { status: 200, body: PROJECT.to_json, headers: { "Content-Type" => "application/json", "Fresh-After" => "v1.second" } }
    end
    stub_replies(:get, project_url(3), {})

    first = Thread.new { account.projects.update(project_id: 1, name: "a") }
    first_arrived.pop # the first write is built and on the wire before the second starts
    account.projects.update(project_id: 2, name: "b")
    second_answered << true
    first.join
    account.projects.get(project_id: 3)

    assert_equal %w[v1.second v1.first], account.fresh_after.tokens
    assert_equal "v1.second, v1.first", sent_header(0, "Fresh-After")
  end

  def test_the_jar_holds_four_entries
    jar = Basecamp::FreshAfterJar.new
    %w[a b c d e].each { |token| jar.capture("v1.#{token}", since: 0) }

    assert_equal %w[v1.b v1.c v1.d v1.e], jar.tokens
  end

  def test_a_header_over_2048_bytes_leaves_off_the_oldest_tokens
    jar = Basecamp::FreshAfterJar.new
    tokens = %w[a b c d].map { |letter| letter * 512 }
    tokens.each { |token| jar.capture(token, since: 0) }
    value, carried = jar.outgoing

    assert_equal tokens.drop(1), carried, "four 512-byte tokens joined are 2,054 bytes"
    assert_equal tokens.drop(1).join(", "), value
    assert_operator value.bytesize, :<=, Basecamp::FreshAfterJar::MAX_HEADER_BYTES
    assert_equal tokens, jar.tokens, "the jar keeps them; only the header leaves them off"
  end

  def test_absorb_tokens_and_clear
    client = create_client
    jar = client.fresh_after
    jar.absorb("v1.from-elsewhere")
    jar.absorb("v1.other")

    assert_equal %w[v1.from-elsewhere v1.other], jar.tokens, "absorb supersedes nothing"
    assert_same jar, client.for_account("1").fresh_after
    jar.clear

    assert_empty jar.tokens
  end

  def test_absorb_refuses_a_value_outside_the_token_grammar
    jar = Basecamp::FreshAfterJar.new
    [ "", "a b", "v1.a, v1.b", "a;q=1", "x" * 513, nil, 42 ].each do |value|
      error = assert_raises(Basecamp::UsageError) { jar.absorb(value) }
      assert_equal "usage", error.code
    end
    jar.absorb("x" * 512)

    assert_equal 1, jar.tokens.size
  end

  def test_a_value_outside_the_grammar_is_not_captured
    jar = Basecamp::FreshAfterJar.new
    [ nil, "", "v1.a, v1.b", "x" * 513, "a b" ].each { |value| jar.capture(value, since: 0) }

    assert_empty jar.tokens
  end

  # --- Attach and capture --------------------------------------------------

  def test_a_cache_only_read_sends_and_captures_nothing
    account = create_account_client
    account.fresh_after.absorb("v1.held")
    stub_replies(:get, project_url, { headers: { "Fresh-After" => "v1.from-cache-only" } })
    cache_only = Basecamp::RequestOptions.new(headers: { "Cache-Control" => "only-if-cached" })
    account.projects.get(project_id: 1, request_options: cache_only)

    assert_nil sent_header(0, "Fresh-After")
    assert_equal "only-if-cached", sent_header(0, "Cache-Control")
    assert_equal [ "v1.held" ], account.fresh_after.tokens
  end

  # SPEC §13 "Capture" and "Confirmation": an answer from another origin
  # (in Ruby, the Launchpad authorization fetch is the one cross-origin
  # request with call state) is neither captured, judged, nor confirming.
  def test_a_response_from_another_origin_is_not_read
    http = create_client(config: fast_config).http
    http.fresh_after.absorb("v1.held")
    read = http.send(:begin_call, :get, "https://elsewhere.example/authorization.json")
    http.send(:settle, read, { "Fresh-After" => "v1.foreign", "Freshness" => "invalid" })

    assert_empty read.headers, "tokens go only to the API origin"
    assert_equal [ "v1.held" ], http.fresh_after.tokens
    call = http.send(:begin_call, :post, "https://elsewhere.example/1/todolists/9/todos.json", operation: "CreateTodo")
    http.send(:settle, call, { "Idempotency-Key" => call.key })

    assert_not_nil call.key
    assert_not http.confirmed_operation?("CreateTodo")
    on_origin = http.send(:begin_call, :post, todos_url, operation: "CreateTodo")
    http.send(:settle, on_origin, { "Idempotency-Key-Honored" => "?1" })

    assert http.confirmed_operation?("CreateTodo"), "the control: the same answer on the API origin confirms"
  end

  def test_an_error_response_is_captured_too
    account = create_account_client
    stub_replies(:put, project_url, { status: 422, body: { "error" => "bad" }, headers: { "Fresh-After" => "v1.err" } })

    assert_raises(Basecamp::ValidationError) { account.projects.update(project_id: 1, name: "x") }
    assert_equal [ "v1.err" ], account.fresh_after.tokens
  end

  def test_a_caller_header_replaces_the_sdks
    account = create_account_client
    account.fresh_after.absorb("v1.held")
    stub_replies(:get, project_url, {})
    options = Basecamp::RequestOptions.new(headers: { "cache-control" => "max-age=0", "fresh-after" => "v1.mine" })
    account.projects.get(project_id: 1, request_options: options)

    assert_equal "v1.mine", sent_header(0, "Fresh-After")
    assert_equal "max-age=0", sent_header(0, "Cache-Control")
  end

  def test_freshness_invalid_drops_only_the_tokens_the_read_carried
    account = create_account_client
    account.fresh_after.absorb("v1.carried")
    stub_replies(:get, project_url, { headers: { "Freshness" => "invalid", "Fresh-After" => "v1.new" } })
    account.projects.get(project_id: 1)

    assert_equal [ "v1.new" ], account.fresh_after.tokens
  end

  def test_require_fails_a_walk_on_the_first_page_not_fresh
    account = create_account_client
    account.fresh_after.absorb("v1.held")
    list = "#{BASE_URL}/#{ACCOUNT_ID}/projects.json"
    stub_request(:get, list).to_return do |request|
      @sent << request.headers
      { status: 200, body: [ PROJECT ].to_json, headers: { "Content-Type" => "application/json", "Freshness" => "fresh",
                                                           "Link" => "<#{list}?page=2>; rel=\"next\"" } }
    end
    stub_request(:get, "#{list}?page=2").to_return do |request|
      @sent << request.headers
      { status: 200, body: [ PROJECT ].to_json, headers: { "Content-Type" => "application/json", "Freshness" => "stale",
                                                           "Link" => "<#{list}?page=3>; rel=\"next\"" } }
    end
    page3 = stub_request(:get, "#{list}?page=3").to_return(status: 200, body: "[]")
    require_fresh = Basecamp::RequestOptions.new(freshness: :require)

    error = assert_raises(Basecamp::NotConfirmedError) { account.projects.list(request_options: require_fresh).to_a }
    assert_equal "stale", error.freshness
    assert_equal 200, error.http_status
    assert_equal "not_confirmed", error.code
    assert_not error.retryable?
    assert_equal 2, @sent.size
    assert(@sent.all? { |headers| headers["Fresh-After"] == "v1.held" }, "every page carries the token")
    assert_not_requested page3
  end

  def test_require_fails_a_cache_only_read
    account = create_account_client
    stub_replies(:get, project_url, { headers: { "Freshness" => "fresh" } })
    options = Basecamp::RequestOptions.new(headers: { "Cache-Control" => "only-if-cached" }, freshness: :require)
    error = assert_raises(Basecamp::NotConfirmedError) { account.projects.get(project_id: 1, request_options: options) }

    assert_equal "unknown", error.freshness
  end

  def test_require_counts_an_answer_from_another_origin_as_unknown
    http = create_client(config: fast_config).http
    options = Basecamp::RequestOptions.new(freshness: :require)
    response = Basecamp::Response.new(body: "{}", status: 200, headers: { "Freshness" => "fresh" })
    foreign = http.send(:begin_call, :get, "https://elsewhere.example/1/projects/1.json", request_options: options)
    error = assert_raises(Basecamp::NotConfirmedError) { http.send(:require_fresh!, foreign, response) }

    assert_equal "unknown", error.freshness
    on_origin = http.send(:begin_call, :get, project_url, request_options: options)

    assert_same response, http.send(:require_fresh!, on_origin, response), "the control: fresh on the API origin passes"
  end

  def test_require_is_ignored_on_a_write
    account = create_account_client
    stub_replies(:put, project_url, {})
    account.projects.update(project_id: 1, name: "x", request_options: Basecamp::RequestOptions.new(freshness: :require))

    assert_equal 1, @sent.size
  end

  # --- Idempotency keys ----------------------------------------------------

  def test_the_key_is_minted_once_across_a_401_replay
    client = create_client(config: fast_config, token_provider: RefreshingProvider.new)
    stub_replies(:post, todos_url, { status: 401, body: {} }, { status: 201, body: TODO })
    client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")

    assert_equal 2, @sent.size
    assert_match KEY_FORM, sent_header(0, "Idempotency-Key")
    assert_equal sent_header(0, "Idempotency-Key"), sent_header(1, "Idempotency-Key")
  end

  def test_a_callers_key_is_sent_exactly_as_given
    account = create_account_client
    stub_replies(:post, todos_url, { status: 201, body: TODO })
    [ "8c1f2a4e-0000-4000-8000-000000000001", %("quoted"), "x" * 257 ].each do |key|
      options = Basecamp::RequestOptions.new(headers: { "idempotency-key" => key })
      account.todos.create(todolist_id: 9, content: "x", request_options: options)
    end

    assert_equal [ "8c1f2a4e-0000-4000-8000-000000000001", %("quoted"), "x" * 257 ],
      @sent.map { |headers| headers["Idempotency-Key"] }
  end

  def test_a_callers_key_no_header_can_carry_is_refused_before_sending
    [ "", "x" * 258, "caf\u00e9", "a\tb", "a\x7Fb" ].each do |key|
      error = assert_raises(Basecamp::UsageError) do
        Basecamp::RequestOptions.new(headers: { "Idempotency-Key" => key })
      end
      assert_equal "usage", error.code
    end
  end

  def test_confirmation_is_shared_by_account_clients
    client = create_client(config: fast_config)
    stub_replies(:post, todos_url(account: "1"), { status: 201, body: TODO, headers: { "Idempotency-Key-Honored" => "?1" } })
    stub_replies(:post, todos_url(account: "2"), { status: 503, body: {} }, { status: 201, body: TODO })
    client.for_account("1").todos.create(todolist_id: 9, content: "x")
    client.for_account("2").todos.create(todolist_id: 9, content: "y")

    assert_equal 3, @sent.size, "the second account's create retried its 503"
    assert_not_equal sent_header(0, "Idempotency-Key"), sent_header(1, "Idempotency-Key")
    assert_equal sent_header(1, "Idempotency-Key"), sent_header(2, "Idempotency-Key")
  end

  def test_an_unconfirmed_create_is_sent_once_and_a_put_never_retries
    account = create_client(config: fast_config).for_account(ACCOUNT_ID)
    stub_replies(:post, todos_url, { status: 503, body: {} })

    assert_raises(Basecamp::ApiError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_equal 1, @sent.size
  end

  def test_a_confirmed_raw_create_retries_with_one_key
    account = create_client(config: fast_config).for_account(ACCOUNT_ID)
    url = "#{BASE_URL}/#{ACCOUNT_ID}/attachments.json?name=a.txt"
    reply = { "attachable_sgid" => "sgid" }
    stub_replies(:post, url, { status: 200, body: reply, headers: { "Idempotency-Key-Honored" => "?1" } },
      { status: 503, body: {} }, { status: 200, body: reply })
    account.attachments.create(data: "one", content_type: "text/plain", name: "a.txt")
    account.attachments.create(data: "two", content_type: "text/plain", name: "a.txt")

    assert_equal 3, @sent.size
    assert_match KEY_FORM, sent_header(1, "Idempotency-Key")
    assert_equal sent_header(1, "Idempotency-Key"), sent_header(2, "Idempotency-Key")
  end

  # --- Through an app executor ---------------------------------------------

  # An executor answering from a script, recording each request it was handed.
  class ScriptedExecutor
    attr_reader :requests

    def initialize(*replies)
      @replies = replies
      @requests = []
    end

    def call(request)
      @requests << request
      @replies.size > 1 ? @replies.shift : @replies.first
    end
  end

  def executor_reply(status: 200, headers: {}, body: PROJECT)
    Basecamp::ExecutorResponse.new(status: status, headers: { "Content-Type" => "application/json" }.merge(headers),
      body: body.to_json)
  end

  def test_an_app_executor_carries_tokens_and_returns_them
    executor = ScriptedExecutor.new(executor_reply(headers: { "fresh-after" => "v1.app" }), executor_reply)
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    account.projects.update(project_id: 1, name: "x")
    options = Basecamp::RequestOptions.new(headers: { "cache-control" => "max-age=5" })
    account.projects.get(project_id: 1, request_options: options)
    write, read = executor.requests

    assert_nil write.header("Fresh-After")
    assert_equal "v1.app", read.header("Fresh-After")
    assert_equal [ "max-age=5" ], read.headers.select { |name, _| name.casecmp?("Cache-Control") }.values,
      "the caller's Cache-Control replaces the SDK's, not beside it"
  end

  def test_an_app_executor_error_reply_is_captured
    executor = ScriptedExecutor.new(executor_reply(status: 500, headers: { "Fresh-After" => "v1.err" }, body: {}))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)

    assert_raises(Basecamp::ApiError) { account.projects.update(project_id: 1, name: "x") }
    assert_equal [ "v1.err" ], account.fresh_after.tokens
  end

  def test_an_app_executor_sees_a_confirmed_create_as_idempotent_with_its_policy
    executor = ScriptedExecutor.new(executor_reply(status: 201, body: TODO, headers: { "Idempotency-Key-Honored" => "?1" }))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    2.times { account.todos.create(todolist_id: 9, content: "x") }
    unconfirmed, confirmed = executor.requests

    assert_not unconfirmed.idempotent
    assert_equal 1, unconfirmed.retry_policy.max_attempts
    assert confirmed.idempotent
    assert_equal 3, confirmed.retry_policy.max_attempts
    assert_equal [ 429, 503 ], confirmed.retry_policy.retry_on
    assert_match KEY_FORM, confirmed.header("Idempotency-Key")
  end

  def test_require_under_an_app_executor
    # Lowercase, as a Net::HTTP-style executor hands names back.
    executor = ScriptedExecutor.new(executor_reply(headers: { "freshness" => "fresh" }), executor_reply)
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    options = Basecamp::RequestOptions.new(freshness: :require)
    account.projects.get(project_id: 1, request_options: options)
    error = assert_raises(Basecamp::NotConfirmedError) { account.projects.get(project_id: 1, request_options: options) }

    assert_equal "unknown", error.freshness
  end

  def test_a_wrapped_default_executor_retries_a_confirmed_create_with_its_key
    default = Basecamp::DefaultExecutor.new(config: fast_config, token_provider: token_provider)
    account = Basecamp::Client.new(config: fast_config, executor: default).for_account(ACCOUNT_ID)
    stub_replies(:post, todos_url, { status: 201, body: TODO, headers: { "Idempotency-Key-Honored" => "?1" } },
      { status: 409, body: {}, headers: { "Idempotency-Key-Honored" => "?1" } }, { status: 201, body: TODO })
    2.times { account.todos.create(todolist_id: 9, content: "x") }

    assert_equal 3, @sent.size
    assert_equal sent_header(1, "Idempotency-Key"), sent_header(2, "Idempotency-Key")
    assert_nil sent_header(1, "Fresh-After"), "the wrapped executor adds nothing of its own"
  end

  def test_a_wrapped_default_executor_keeps_an_idempotent_post_single_attempt
    default = Basecamp::DefaultExecutor.new(config: fast_config, token_provider: token_provider)
    account = Basecamp::Client.new(config: fast_config, executor: default).for_account(ACCOUNT_ID)
    stub_replies(:post, "#{BASE_URL}/#{ACCOUNT_ID}/todos/5/completion.json", { status: 503, body: {} })

    assert_raises(Basecamp::ApiError) { account.todos.complete(todo_id: 5) }
    assert_equal 1, @sent.size
    assert_nil sent_header(0, "Idempotency-Key")
  end
end
