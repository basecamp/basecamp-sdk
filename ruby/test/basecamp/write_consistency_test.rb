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
  KEY_FORM = /\A"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"\z/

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
    jar.capture("v1.a")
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

  def test_serial_writes_and_overlapping_ones_answered_in_reverse_keep_both
    jar = Basecamp::FreshAfterJar.new
    jar.capture("v1.a")
    jar.capture("v1.b")

    assert_equal %w[v1.a v1.b], jar.tokens, "a newer token replaces no older one"

    jar.clear
    # Two writes in flight at once, answered b then a.
    jar.capture("v1.b")
    jar.capture("v1.a")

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
    %w[a b c d e].each { |token| jar.capture("v1.#{token}") }

    assert_equal %w[v1.b v1.c v1.d v1.e], jar.tokens
  end

  def test_a_header_over_2048_bytes_leaves_off_the_oldest_tokens
    jar = Basecamp::FreshAfterJar.new
    tokens = %w[a b c d].map { |letter| letter * 512 }
    tokens.each { |token| jar.capture(token) }
    value = jar.outgoing

    assert_equal tokens.drop(1).join(", "), value, "four 512-byte tokens joined are 2,054 bytes"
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

  def test_the_jar_keeps_frozen_copies_of_its_tokens
    jar = Basecamp::FreshAfterJar.new
    given = +"v1.mine"
    jar.absorb(given)
    given << "!bad"
    captured = +"v1.captured"
    jar.capture(captured)
    captured << "!bad"

    assert_equal %w[v1.mine v1.captured], jar.tokens, "a String changed after absorb or capture changes no entry"
    assert(jar.tokens.all?(&:frozen?), "a returned token cannot be changed in place")
    assert_equal "v1.mine, v1.captured", jar.outgoing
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
    [ nil, "", "v1.a, v1.b", "x" * 513, "a b" ].each { |value| jar.capture(value) }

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

  CACHE_ONLY = Basecamp::RequestOptions.new(headers: { "Cache-Control" => "only-if-cached" })

  # SPEC §13 "Capture": only a GET or HEAD can be cache-only. A write whose
  # caller headers carry only-if-cached still reached the origin, so its
  # answer is captured, though the header goes out as given.
  def test_a_put_carrying_only_if_cached_still_captures_its_fresh_after
    account = create_account_client
    stub_replies(:put, project_url, { headers: { "Fresh-After" => "v1.put" } })
    account.projects.update(project_id: 1, name: "x", request_options: CACHE_ONLY)

    assert_equal "only-if-cached", sent_header(0, "Cache-Control")
    assert_equal [ "v1.put" ], account.fresh_after.tokens
  end

  # And its answer says what the origin does with keys: an honoured header
  # makes support honoured, a 2xx without it withdraws.
  def test_a_post_carrying_only_if_cached_still_captures_and_observes_support
    account = create_account_client
    stub_replies(:post, todos_url,
      { status: 201, body: TODO, headers: HONOURED.merge("Fresh-After" => "v1.post") },
      { status: 201, body: TODO })
    account.todos.create(todolist_id: 9, content: "x", request_options: CACHE_ONLY)

    assert_equal "only-if-cached", sent_header(0, "Cache-Control")
    assert_equal [ "v1.post" ], account.fresh_after.tokens
    assert_predicate account.http.idempotency, :honoured?
    account.todos.create(todolist_id: 9, content: "y", request_options: CACHE_ONLY)

    assert_equal :not_honoured, account.http.idempotency.state, "a 2xx without the header withdraws"
  end

  # SPEC §13 "Capture" and "Support, per origin": an answer from another
  # origin (in Ruby, the Launchpad authorization fetch is the one
  # cross-origin request with call state) is neither captured, judged, nor
  # read for support.
  def test_a_response_from_another_origin_is_not_read
    http = create_client(config: fast_config).http
    http.fresh_after.absorb("v1.held")
    read = http.send(:begin_call, :get, "https://elsewhere.example/authorization.json")
    http.send(:settle, read, { "Fresh-After" => "v1.foreign" }, 200)

    assert_empty read.headers, "tokens go only to the API origin"
    assert_equal [ "v1.held" ], http.fresh_after.tokens
    call = http.send(:begin_call, :post, "https://elsewhere.example/1/todolists/9/todos.json", operation: "CreateTodo")
    http.send(:settle, call, { "Idempotency-Key-Honored" => "?1" }, 201)

    assert_not_nil call.key
    assert_equal :unknown, http.idempotency.state
    on_origin = http.send(:begin_call, :post, todos_url, operation: "CreateTodo")
    http.send(:settle, on_origin, { "Idempotency-Key-Honored" => "?1" }, 201)

    assert_equal :honoured, http.idempotency.state, "the control: the same answer on the API origin advertises"
  end

  # SPEC §13 "Capture", §14: download hop 1 is an API-origin answer, so its
  # token is captured and it says what the origin does with keys; hop 2,
  # storage's, is never read.
  def test_download_hop_one_captures_and_observes_and_hop_two_does_not
    account = create_account_client
    stub_request(:get, "#{BASE_URL}/#{ACCOUNT_ID}/attachments/abc/download/report.pdf")
      .to_return(status: 302, headers: { "Location" => "https://storage.example/signed?sig=x",
        "Fresh-After" => "v1.hop-one" }.merge(HONOURED))
    stub_request(:get, "https://storage.example/signed?sig=x")
      .to_return(status: 200, body: "pdf", headers: { "Content-Type" => "application/pdf",
        "Fresh-After" => "v1.storage", "Idempotency-Key-Honored" => "?0" })

    assert_equal "pdf", account.download_url("#{BASE_URL}/#{ACCOUNT_ID}/attachments/abc/download/report.pdf").body
    assert_equal [ "v1.hop-one" ], account.fresh_after.tokens
    assert_predicate account.http.idempotency, :honoured?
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

  def test_an_unrecognised_freshness_drops_nothing
    account = create_account_client
    account.fresh_after.absorb("v1.carried")
    stub_replies(:get, project_url, { headers: { "Freshness" => "invalid", "Fresh-After" => "v1.new" } })
    account.projects.get(project_id: 1)

    assert_equal %w[v1.carried v1.new], account.fresh_after.tokens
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

  # Cache-only is judged from the request as configure left it: a hook that
  # adds only-if-cached makes the read cache-only though the caller's options
  # never said so. No cache sits on this stack, so the stub stands in for
  # one, answering only a request carrying only-if-cached with a stored
  # response that names a token, Freshness: fresh and support.
  def test_a_read_configure_made_cache_only_captures_nothing_and_never_confirms_require
    account = create_account_client
    account.fresh_after.absorb("v1.held")
    stub_request(:get, project_url).to_return do |request|
      @sent << request.headers
      if Basecamp::Http.only_if_cached?(request.headers["Cache-Control"])
        { status: 200, body: PROJECT.to_json,
          headers: { "Content-Type" => "application/json", "Fresh-After" => "v1.from-cache", "Freshness" => "fresh" }
            .merge(HONOURED) }
      else
        { status: 500, body: "{}" }
      end
    end
    hook = ->(req) { req.headers["Cache-Control"] = "only-if-cached" }

    account.projects.get(project_id: 1, request_options: Basecamp::RequestOptions.new(configure: hook))
    error = assert_raises(Basecamp::NotConfirmedError) do
      account.projects.get(project_id: 1, request_options: Basecamp::RequestOptions.new(configure: hook, freshness: :require))
    end

    assert_equal 2, @sent.size, "both reads were answered as cache-only"
    assert_equal "unknown", error.freshness
    assert_equal [ "v1.held" ], account.fresh_after.tokens, "the jar is unchanged"
    assert_predicate account.http.idempotency, :unknown?, "support is unchanged"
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

  PROFILE = { "id" => 1, "name" => "Me" }.freeze
  HONOURED = { "Idempotency-Key-Honored" => "?1" }.freeze

  def profile_url(account: ACCOUNT_ID)
    "#{BASE_URL}/#{account}/my/profile.json"
  end

  # Answers the probe with a 200, advertising or not, recording its headers
  # in @probes.
  def stub_probe(account: ACCOUNT_ID, headers: {})
    @probes = []
    stub_request(:get, profile_url(account: account)).to_return do |request|
      @probes << request.headers
      { status: 200, body: PROFILE.to_json, headers: { "Content-Type" => "application/json" }.merge(headers) }
    end
  end

  # A client whose origin a first answer said honours keys.
  def honoured_client(token_provider: nil, **overrides)
    create_client(config: fast_config(**overrides), token_provider: token_provider).tap do |client|
      client.http.idempotency.observe(200, Faraday::Utils::Headers.new.update(HONOURED))
    end
  end

  def outcome_unknown_body(code)
    { "error" => "Idempotency refusal", "code" => code }
  end

  def test_a_minted_key_is_a_uuidv7_of_its_mint_time
    random = Object.new
    def random.bytes(count) = "\xFF".b * count

    key = Basecamp::Idempotency.mint(now: Time.at(Rational(1_721_000_000_123, 1000)), random: random)

    # 1_721_000_000_123 ms is 0x0190_b397_fa7b; version 7, variant 10, and
    # the random bits all ones.
    assert_equal %("0190b397-fa7b-7fff-bfff-ffffffffffff"), key
    zero = Object.new
    def zero.bytes(count) = "\x00".b * count

    assert_equal %("00000000-0000-7000-8000-000000000000"), Basecamp::Idempotency.mint(now: Time.at(0), random: zero)
    assert_match KEY_FORM, Basecamp::Idempotency.mint
  end

  def test_a_create_carries_the_key_minted_at_its_first_send
    client = create_client(config: fast_config)
    client.http.idempotency_clock = -> { Time.at(Rational(1_721_000_000_123, 1000)) }
    stub_replies(:post, todos_url, { status: 201, body: TODO })
    client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")

    key = sent_header(0, "Idempotency-Key")

    assert_match KEY_FORM, key
    assert_equal 1_721_000_000_123, key.delete('"-')[0, 12].to_i(16), "the first 48 bits are the mint time in ms"
  end

  def test_a_create_the_app_names_itself_is_keyed_and_an_unnamed_post_is_not
    client = honoured_client(max_retries: 3)
    stub_replies(:post, "#{BASE_URL}/#{ACCOUNT_ID}/widgets.json",
      { status: 503, body: {} }, { status: 201, body: {}, headers: HONOURED })
    account = client.for_account(ACCOUNT_ID)
    account.post("/widgets.json", body: {}, operation: "CreateWidget")
    account.post("/widgets.json", body: {})

    assert_equal 3, @sent.size, "the first was retried, as the origin honours keys"
    assert_match KEY_FORM, sent_header(0, "Idempotency-Key")
    assert_equal sent_header(0, "Idempotency-Key"), sent_header(1, "Idempotency-Key")
    assert_nil sent_header(2, "Idempotency-Key")
  end

  def test_the_key_is_minted_once_across_a_401_replay
    client = create_client(config: fast_config(max_retries: 1), token_provider: RefreshingProvider.new)
    stub_replies(:post, todos_url, { status: 401, body: {} }, { status: 201, body: TODO })
    client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")

    assert_equal 2, @sent.size, "the replay is the mutation path's, uncounted, at a budget of one"
    assert_match KEY_FORM, sent_header(0, "Idempotency-Key")
    assert_equal sent_header(0, "Idempotency-Key"), sent_header(1, "Idempotency-Key")
  end

  def test_the_key_is_one_across_retries_and_a_401_replay_on_an_honoured_origin
    client = honoured_client(token_provider: RefreshingProvider.new, max_retries: 3)
    stub_replies(:post, todos_url, { status: 503, body: {} }, { status: 401, body: {} }, { status: 503, body: {} },
      { status: 201, body: TODO })
    client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")

    assert_equal 4, @sent.size
    assert_equal 1, @sent.map { |headers| headers["Idempotency-Key"] }.uniq.size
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

  def test_support_is_set_by_the_header_at_any_status_and_withdrawn_by_a_2xx_without_it
    support = Basecamp::Idempotency::Support.new
    headers = ->(hash) { Faraday::Utils::Headers.new.update(hash) }

    assert_predicate support, :unknown?
    support.observe(404, headers.({}))
    support.observe(500, headers.({}))

    assert_predicate support, :unknown?, "an error without the header says nothing"
    support.observe(409, headers.(HONOURED))

    assert_predicate support, :honoured?
    support.observe(304, headers.({}))
    support.observe(200, headers.({}), revalidated: true)

    assert_predicate support, :honoured?, "a 304, and a 2xx a cache made of one, never withdraw"
    support.observe(201, headers.({ "Idempotency-Key-Honored" => "?0" }))

    assert_equal :not_honoured, support.state
    support.observe(304, headers.(HONOURED))

    assert_predicate support, :honoured?, "a 304 carrying the header advertises"
  end

  def test_support_is_shared_by_account_clients
    client = create_client(config: fast_config)
    stub_replies(:get, project_url(account: "1"), { status: 200, headers: HONOURED })
    stub_replies(:post, todos_url(account: "2"), { status: 503, body: {} }, { status: 201, body: TODO })
    client.for_account("1").projects.get(project_id: 1)
    client.for_account("2").todos.create(todolist_id: 9, content: "y")

    assert_equal 3, @sent.size, "the second account's create retried its 503"
    assert_equal sent_header(1, "Idempotency-Key"), sent_header(2, "Idempotency-Key")
    assert_not_equal client.http.idempotency, create_client(config: fast_config).http.idempotency,
      "each client knows its own origin"
  end

  def test_a_create_on_an_unknown_origin_is_sent_once_and_a_5xx_sends_no_probe
    [ 500, 502, 503, 504 ].each do |status|
      WebMock.reset!
      @sent.clear
      account = create_client(config: fast_config).for_account(ACCOUNT_ID)
      stub_probe(headers: HONOURED)
      stub_replies(:post, todos_url, { status: status, body: {} })

      error = assert_raises(Basecamp::ApiError, status.to_s) { account.todos.create(todolist_id: 9, content: "x") }
      assert_equal 1, @sent.size, status
      assert_empty @probes, "a #{status} is an answer, not a lost response"
      assert_equal sent_header(0, "Idempotency-Key"), error.idempotency_key
    end
  end

  def test_a_lost_response_probes_once_with_no_fresh_after_key_or_capture
    client = create_client(config: fast_config)
    client.fresh_after.absorb("v1.held")
    stub_probe(headers: { "Fresh-After" => "v1.probe" })
    stub_request(:post, todos_url).to_raise(Errno::ECONNRESET)
    options = Basecamp::RequestOptions.new(headers: { "X-Mine" => "1" })

    error = assert_raises(Basecamp::NetworkError) do
      client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x", request_options: options)
    end
    assert_equal 1, @probes.size
    probe = @probes.first

    assert_nil probe["Fresh-After"]
    assert_nil probe["Idempotency-Key"]
    assert_nil probe["X-Mine"], "none of the call's request options"
    assert_equal [ "v1.held" ], client.fresh_after.tokens, "the probe captures nothing but support"
    assert_equal :not_honoured, client.http.idempotency.state
    assert_match KEY_FORM, error.idempotency_key
    assert_not error.retryable?, "a lost create is not safe to resend blind"
  end

  def test_a_probe_that_advertises_resends_the_create_under_its_key
    client = create_client(config: fast_config)
    stub_probe(headers: HONOURED)
    keys = []
    stub_request(:post, todos_url).to_raise(Errno::ECONNRESET).then.to_return do |request|
      keys << request.headers["Idempotency-Key"]
      { status: 201, body: TODO.to_json, headers: { "Content-Type" => "application/json" } }
    end
    client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")

    assert_equal 1, @probes.size
    assert_requested :post, todos_url, times: 2
    assert_match KEY_FORM, keys.first
  end

  def test_no_probe_when_the_request_never_left_or_support_is_known
    account = create_client(config: fast_config).for_account(ACCOUNT_ID)
    stub_probe
    stub_request(:post, todos_url).to_raise(Errno::ECONNREFUSED)

    assert_raises(Basecamp::NetworkError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_empty @probes, "a refused connection sent nothing"

    known = create_client(config: fast_config)
    known.http.idempotency.observe(200, Faraday::Utils::Headers.new)
    stub_request(:post, todos_url).to_return(status: 500, body: "{}")

    assert_raises(Basecamp::ApiError) { known.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x") }
    assert_empty @probes, "support is known: not honoured"
  end

  def test_no_probe_when_the_call_could_not_resend
    stub_probe(headers: HONOURED)
    stub_request(:post, todos_url).to_raise(Errno::ECONNRESET)
    client = create_client(config: fast_config(max_retries: 1))

    error = assert_raises(Basecamp::NetworkError) do
      client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")
    end
    assert_empty @probes, "one attempt allowed: a probe could lead to no resend"
    assert_predicate client.http.idempotency, :unknown?
    assert_match KEY_FORM, error.idempotency_key
    assert_not error.retryable?
  end

  def test_a_probe_that_fails_leaves_the_creates_own_error
    account = create_client(config: fast_config).for_account(ACCOUNT_ID)
    stub_request(:get, profile_url).to_raise(Errno::ECONNRESET)
    stub_request(:post, todos_url).to_raise(Errno::ECONNRESET)

    error = assert_raises(Basecamp::NetworkError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_match KEY_FORM, error.idempotency_key
    assert_requested :get, profile_url, times: 1
    assert_requested :post, todos_url, times: 1
    assert_predicate account.http.idempotency, :unknown?
  end

  # SPEC §13 "Probe on ambiguity": one probe. A 401 on it with a refreshable
  # token provider is its answer, not a cue to refresh and send a second.
  def test_a_probe_answered_401_is_not_replayed_after_a_refresh
    provider = RefreshingProvider.new
    account = create_client(config: fast_config, token_provider: provider).for_account(ACCOUNT_ID)
    stub_request(:get, profile_url).to_return(status: 401, body: "{}", headers: { "Content-Type" => "application/json" })
    stub_request(:post, todos_url).to_raise(Errno::ECONNRESET)

    error = assert_raises(Basecamp::NetworkError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_match KEY_FORM, error.idempotency_key
    assert_requested :get, profile_url, times: 1
    assert_requested :post, todos_url, times: 1
    assert_predicate account.http.idempotency, :unknown?
  end

  KEY_REFUSAL = /configure may not add, remove or change the Idempotency-Key/
  KEY_HOOKS = {
    "removed" => ->(req) { req.headers.delete("Idempotency-Key") },
    "replaced" => ->(req) { req.headers["Idempotency-Key"] = %("mine") },
    "replaced in another case" => ->(req) { req.headers["idempotency-key"] = %("mine") }
  }.freeze

  # SPEC §13 "The key is the SDK's, not configure's": a hook that removes or
  # replaces the key is refused before the request is sent, on an origin that
  # honours keys and on one not known to (the minted key, which a 400
  # idempotency_unsupported would otherwise resend without).
  def test_a_configure_that_removes_or_replaces_the_key_is_refused_and_nothing_is_sent
    { "honoured" => -> { honoured_client }, "unknown" => -> { create_client(config: fast_config) } }.each do |origin, build|
      KEY_HOOKS.each do |label, hook|
        WebMock.reset!
        @sent.clear
        stub_replies(:post, todos_url, { status: 400, body: outcome_unknown_body("idempotency_unsupported"), headers: HONOURED })
        account = build.call.for_account(ACCOUNT_ID)

        error = assert_raises(Basecamp::UsageError, "#{origin}, #{label}") do
          account.todos.create(todolist_id: 9, content: "x", request_options: Basecamp::RequestOptions.new(configure: hook))
        end
        assert_match KEY_REFUSAL, error.message
        assert_empty @sent, "#{origin}, #{label}: no POST reached the transport"
        assert_nil error.idempotency_key, "#{origin}, #{label}: nothing went out, so no key"
      end
    end
  end

  # The key is snapshotted by value: a hook that rewrites the header's String
  # in place (String#replace) changed it as surely as one that assigns.
  def test_a_configure_that_changes_the_key_in_place_is_refused_and_nothing_is_sent
    in_place = ->(req) { req.headers["Idempotency-Key"].replace(%("mine")) }
    stub_replies(:post, todos_url, { status: 201, body: TODO })

    error = assert_raises(Basecamp::UsageError) do
      create_account_client.todos.create(todolist_id: 9, content: "x",
        request_options: Basecamp::RequestOptions.new(configure: in_place))
    end
    assert_match KEY_REFUSAL, error.message
    assert_empty @sent, "first attempt: no POST reached the transport"
    assert_nil error.idempotency_key, "nothing went out, so no key"
  end

  def test_a_retry_whose_configure_changed_the_key_in_place_is_refused_and_not_sent
    in_place = ->(req) { req.headers["Idempotency-Key"].replace(%("mine")) }
    stub_replies(:post, todos_url, { status: 503, body: {} }, { status: 201, body: TODO })
    stub_probe
    attempts = 0
    later = lambda do |req|
      attempts += 1
      in_place.call(req) if attempts > 1
    end

    error = assert_raises(Basecamp::UsageError) do
      honoured_client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x",
        request_options: Basecamp::RequestOptions.new(configure: later))
    end
    assert_match KEY_REFUSAL, error.message
    assert_equal 2, attempts
    assert_equal 1, @sent.size, "the retry after the 503: exactly one POST reached the transport"
    assert_match KEY_FORM, sent_header(0, "Idempotency-Key")
    assert_equal sent_header(0, "Idempotency-Key"), error.idempotency_key, "the key attempt 1 sent"
    assert_empty @probes
  end

  # Nor may a hook add a key to a request that carries none: a read, or the
  # keyless resend of a refused minted key.
  def test_a_configure_that_adds_a_key_to_a_read_is_refused_and_nothing_is_sent
    stub_replies(:get, project_url, { status: 200, body: PROJECT })
    add = ->(req) { req.headers["Idempotency-Key"] = %("mine") }
    account = create_account_client

    error = assert_raises(Basecamp::UsageError) do
      account.projects.get(project_id: 1, request_options: Basecamp::RequestOptions.new(configure: add))
    end
    assert_match KEY_REFUSAL, error.message
    assert_empty @sent, "no GET reached the transport"
  end

  def test_a_configure_that_adds_a_key_to_the_keyless_resend_is_refused_and_it_is_not_sent
    account = create_account_client
    stub_replies(:post, todos_url, { status: 400, body: outcome_unknown_body("idempotency_unsupported"), headers: HONOURED })
    keep_or_add = ->(req) { req.headers["Idempotency-Key"] ||= %("mine") }

    error = assert_raises(Basecamp::UsageError) do
      account.todos.create(todolist_id: 9, content: "x", request_options: Basecamp::RequestOptions.new(configure: keep_or_add))
    end
    assert_match KEY_REFUSAL, error.message
    assert_equal 1, @sent.size, "only the keyed POST: the keyless resend the hook gave a key was not sent"
    assert_match KEY_FORM, sent_header(0, "Idempotency-Key")
    assert_equal sent_header(0, "Idempotency-Key"), error.idempotency_key, "the key the keyed POST sent"
  end

  def test_a_create_whose_configure_kept_its_key_is_resent_under_it
    sent = []
    stub_request(:post, todos_url).to_return do |request|
      sent << request.headers["Idempotency-Key"]
      raise Errno::ECONNRESET if sent.size == 1

      { status: 201, body: TODO.to_json, headers: { "Content-Type" => "application/json" } }
    end
    options = Basecamp::RequestOptions.new(configure: ->(req) { req.headers["X-Mine"] = "1" })
    honoured_client.for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x", request_options: options)

    assert_equal 2, sent.size, "the control: a configure that leaves the key alone keeps the retry"
    assert_match KEY_FORM, sent.first
    assert_equal sent.first, sent.last
  end

  # A hook that keeps the key on the first attempt and removes or replaces it
  # on the retry: the retry is refused unsent, and the call ends with the
  # usage error, nothing more sent and nothing probed.
  def test_a_retry_whose_configure_changed_its_key_is_refused_and_not_sent
    KEY_HOOKS.each do |label, change|
      [ { status: 503, body: {} }, :reset ].each do |failure|
        WebMock.reset!
        sent = []
        stub_request(:post, todos_url).to_return do |request|
          sent << request.headers["Idempotency-Key"]
          raise Errno::ECONNRESET if failure == :reset

          { status: 503, body: "{}", headers: { "Content-Type" => "application/json" } }
        end
        stub_probe
        attempts = 0
        hook = lambda do |req|
          attempts += 1
          change.call(req) if attempts > 1
        end
        account = honoured_client.for_account(ACCOUNT_ID)

        error = assert_raises(Basecamp::UsageError, "#{label} after #{failure}") do
          account.todos.create(todolist_id: 9, content: "x", request_options: Basecamp::RequestOptions.new(configure: hook))
        end
        assert_match KEY_REFUSAL, error.message
        assert_equal 2, attempts, "#{label} after #{failure}: configure ran for the retry, and no further attempt"
        assert_equal 1, sent.size, "#{label} after #{failure}: exactly one POST reached the transport"
        assert_match KEY_FORM, sent.first
        assert_equal sent.first, error.idempotency_key, "#{label} after #{failure}: the key attempt 1 sent"
        assert_empty @probes, "#{label} after #{failure}: nothing probed"
      end
    end
  end

  # The 401 replay is an attempt too: one whose configure changed the key is
  # refused unsent.
  def test_a_401_replay_whose_configure_changed_its_key_is_refused_and_not_sent
    sent = []
    stub_request(:post, todos_url).to_return do |request|
      sent << request.headers["Idempotency-Key"]
      { status: 401, body: "{}", headers: { "Content-Type" => "application/json" } }
    end
    attempts = 0
    hook = lambda do |req|
      attempts += 1
      req.headers.delete("Idempotency-Key") if attempts > 1
    end
    account = honoured_client(token_provider: RefreshingProvider.new).for_account(ACCOUNT_ID)

    error = assert_raises(Basecamp::UsageError) do
      account.todos.create(todolist_id: 9, content: "x", request_options: Basecamp::RequestOptions.new(configure: hook))
    end
    assert_match KEY_REFUSAL, error.message
    assert_equal 2, attempts
    assert_equal 1, sent.size
    assert_equal sent.first, error.idempotency_key, "the key the 401'd attempt sent"
  end

  def test_an_honoured_origin_retries_a_409_in_progress_and_not_a_plain_409
    account = honoured_client.for_account(ACCOUNT_ID)
    stub_replies(:post, todos_url, { status: 409, body: outcome_unknown_body("idempotency_in_progress"), headers: HONOURED },
      { status: 201, body: TODO })
    account.todos.create(todolist_id: 9, content: "x")

    assert_equal 2, @sent.size
    @sent.clear
    WebMock.reset!
    stub_replies(:post, todos_url, { status: 409, body: { "error" => "Conflict" } }, { status: 201, body: TODO })

    error = assert_raises(Basecamp::ApiError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_equal 1, @sent.size
    assert_equal 409, error.http_status
  end

  def test_each_outcome_unknown_refusal_is_its_own_error_with_the_key
    { 409 => %w[idempotency_outcome_unknown idempotency_unreplayable], 410 => %w[idempotency_key_expired] }.each do |status, codes|
      codes.each do |code|
        WebMock.reset!
        @sent.clear
        account = honoured_client.for_account(ACCOUNT_ID)
        stub_replies(:post, todos_url, { status: status, body: outcome_unknown_body(code),
          headers: HONOURED.merge("X-Request-Id" => "req-1") })

        error = assert_raises(Basecamp::OutcomeUnknownError, code) { account.todos.create(todolist_id: 9, content: "x") }
        assert_equal 1, @sent.size, code
        assert_equal "outcome_unknown", error.code
        assert_equal status, error.http_status
        assert_equal sent_header(0, "Idempotency-Key"), error.idempotency_key
        assert_equal "req-1", error.request_id
        assert_not error.retryable?
        assert_equal 7, error.exit_code
        assert_kind_of Basecamp::ApiError, error, "a handler for API errors still catches it"
      end
    end
  end

  def test_a_refused_minted_key_is_resent_once_without_it_and_a_callers_is_not
    account = create_account_client
    refusal = { status: 400, body: outcome_unknown_body("idempotency_unsupported"), headers: HONOURED }
    stub_replies(:post, todos_url, refusal)

    error = assert_raises(Basecamp::ValidationError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_equal 2, @sent.size, "resent once, and the resend is never itself resent or retried"
    assert_match KEY_FORM, sent_header(0, "Idempotency-Key")
    assert_nil sent_header(1, "Idempotency-Key")
    assert_nil error.idempotency_key, "the resend sent no key"

    @sent.clear
    options = Basecamp::RequestOptions.new(headers: { "Idempotency-Key" => "k-1" })

    error = assert_raises(Basecamp::ValidationError) do
      account.todos.create(todolist_id: 9, content: "x", request_options: options)
    end
    assert_equal 1, @sent.size
    assert_equal "k-1", error.idempotency_key
  end

  def test_the_key_rides_every_error_of_a_keyed_create_and_no_other
    account = create_account_client
    stub_replies(:post, todos_url, { status: 422, body: { "error" => "bad" } })
    stub_replies(:put, project_url, { status: 422, body: { "error" => "bad" } })

    create = assert_raises(Basecamp::ValidationError) { account.todos.create(todolist_id: 9, content: "x") }
    update = assert_raises(Basecamp::ValidationError) { account.projects.update(project_id: 1, name: "x") }
    assert_equal "validation", create.code
    assert_equal sent_header(0, "Idempotency-Key"), create.idempotency_key
    assert_nil update.idempotency_key
  end

  # A 201 the SDK cannot decode (a person id at a declared site off its
  # grammar, or a body that is not JSON) is a create that may have happened:
  # its error carries the key the request sent.
  UNDECODABLE = { "id" => 2, "content" => "T", "creator" => { "id" => 1.5 } }.freeze

  def stub_raw(method, url, *replies)
    stub_request(method, url).to_return(*replies.map do |reply|
      { status: reply.fetch(:status), body: reply.fetch(:body),
        headers: { "Content-Type" => "application/json" }.merge(reply.fetch(:headers, {})) }
    end)
  end

  def test_a_keyed_creates_undecodable_201_carries_the_key
    account = create_account_client
    recorded = []
    stub_request(:post, todos_url).to_return do |request|
      recorded << request.headers["Idempotency-Key"]
      { status: 201, body: UNDECODABLE.to_json, headers: { "Content-Type" => "application/json" } }
    end

    error = assert_raises(Basecamp::ApiError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_match(/person id/, error.message)
    assert_equal recorded.first, error.idempotency_key
    assert_match KEY_FORM, error.idempotency_key
  end

  def test_a_keyed_creates_201_that_is_not_json_keeps_its_parser_error_and_carries_the_key
    account = create_account_client
    stub_raw(:post, todos_url, { status: 201, body: "{" })
    options = Basecamp::RequestOptions.new(headers: { "Idempotency-Key" => "k-1" })

    error = assert_raises(JSON::ParserError) do
      account.todos.create(todolist_id: 9, content: "x", request_options: options)
    end
    assert_equal "k-1", error.idempotency_key
  end

  def test_an_app_executors_keyed_create_undecodable_201_carries_the_key
    executor = ScriptedExecutor.new(executor_reply(status: 201, body: UNDECODABLE))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)

    error = assert_raises(Basecamp::ApiError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_equal executor.requests.first.header("Idempotency-Key"), error.idempotency_key
  end

  # Only a request that carried the key gives its error the key: the
  # keyless resend's own 201, and a PUT, decode-fail with none, and a body
  # that is not JSON fails off a keyless call as it always has.
  def test_an_undecodable_201_from_a_keyless_request_carries_no_key
    account = create_account_client
    refusal = { status: 400, body: outcome_unknown_body("idempotency_unsupported").to_json, headers: HONOURED }
    stub_raw(:post, todos_url, refusal, { status: 201, body: UNDECODABLE.to_json })

    error = assert_raises(Basecamp::ApiError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_match(/person id/, error.message)
    assert_nil error.idempotency_key, "the resend sent no key"

    stub_raw(:put, project_url, { status: 200, body: "{" })
    options = Basecamp::RequestOptions.new(headers: { "Idempotency-Key" => "k-1" })

    assert_raises(JSON::ParserError) { account.projects.update(project_id: 1, name: "x", request_options: options) }
  end

  def test_an_honoured_raw_create_retries_with_one_key
    account = honoured_client.for_account(ACCOUNT_ID)
    url = "#{BASE_URL}/#{ACCOUNT_ID}/attachments.json?name=a.txt"
    reply = { "attachable_sgid" => "sgid" }
    stub_replies(:post, url, { status: 503, body: {} }, { status: 200, body: reply })
    account.attachments.create(data: "two", content_type: "text/plain", name: "a.txt")

    assert_equal 2, @sent.size
    assert_match KEY_FORM, sent_header(0, "Idempotency-Key")
    assert_equal sent_header(0, "Idempotency-Key"), sent_header(1, "Idempotency-Key")
  end

  def test_a_raw_create_retry_whose_configure_dropped_its_key_is_refused_and_not_sent
    account = honoured_client.for_account(ACCOUNT_ID)
    url = "#{BASE_URL}/#{ACCOUNT_ID}/attachments.json?name=a.txt"
    stub_replies(:post, url, { status: 503, body: {} }, { status: 200, body: { "attachable_sgid" => "sgid" } })
    attempts = 0
    hook = lambda do |req|
      attempts += 1
      req.headers.delete("Idempotency-Key") if attempts > 1
    end

    error = assert_raises(Basecamp::UsageError) do
      account.attachments.create(data: "two", content_type: "text/plain", name: "a.txt", \
        request_options: Basecamp::RequestOptions.new(configure: hook))
    end
    assert_match KEY_REFUSAL, error.message
    assert_equal 2, attempts
    assert_equal 1, @sent.size, "exactly one POST reached the transport"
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

  # SPEC §13 "Attach": a read whose caller headers carry only-if-cached (the
  # name in any case, the directive anywhere in the list) is cache-only, and
  # the executor is handed no Fresh-After and no SDK no-cache.
  def test_an_app_executor_read_the_caller_made_cache_only_carries_no_tokens
    executor = ScriptedExecutor.new(executor_reply(headers: { "Fresh-After" => "v1.app" }), executor_reply)
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    account.projects.update(project_id: 1, name: "x")

    assert_equal [ "v1.app" ], account.fresh_after.tokens, "the jar is live"

    options = Basecamp::RequestOptions.new(headers: { "cache-control" => "max-age=0, Only-If-Cached" })
    account.projects.get(project_id: 1, request_options: options)
    read = executor.requests.last

    assert_nil read.header("Fresh-After")
    assert_equal [ "max-age=0, Only-If-Cached" ], read.headers.select { |name, _| name.casecmp?("Cache-Control") }.values
  end

  # Only a GET or HEAD is cache-only on the executor path too: a write the
  # caller sent with only-if-cached is captured and read for support.
  def test_an_app_executor_write_carrying_only_if_cached_still_captures_and_observes_support
    executor = ScriptedExecutor.new(executor_reply(headers: { "Fresh-After" => "v1.put" }),
      executor_reply(status: 201, body: TODO, headers: HONOURED.merge("Fresh-After" => "v1.post")),
      executor_reply(status: 201, body: TODO))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    account.projects.update(project_id: 1, name: "x", request_options: CACHE_ONLY)

    assert_equal "only-if-cached", executor.requests.last.header("Cache-Control")
    assert_equal [ "v1.put" ], account.fresh_after.tokens
    account.todos.create(todolist_id: 9, content: "x", request_options: CACHE_ONLY)

    assert_equal [ "v1.put", "v1.post" ], account.fresh_after.tokens
    assert_predicate account.http.idempotency, :honoured?
    account.todos.create(todolist_id: 9, content: "y", request_options: CACHE_ONLY)

    assert_equal :not_honoured, account.http.idempotency.state, "a 2xx without the header withdraws"
  end

  def test_an_app_executor_error_reply_is_captured
    executor = ScriptedExecutor.new(executor_reply(status: 500, headers: { "Fresh-After" => "v1.err" }, body: {}))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)

    assert_raises(Basecamp::ApiError) { account.projects.update(project_id: 1, name: "x") }
    assert_equal [ "v1.err" ], account.fresh_after.tokens
  end

  def test_an_app_executor_sees_a_create_built_on_an_honoured_origin_as_idempotent_with_its_policy
    executor = ScriptedExecutor.new(executor_reply(status: 201, body: TODO, headers: HONOURED))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    2.times { account.todos.create(todolist_id: 9, content: "x") }
    unknown, honoured = executor.requests

    assert_not unknown.idempotent
    assert_equal 1, unknown.retry_policy.max_attempts
    assert honoured.idempotent
    assert_equal 3, honoured.retry_policy.max_attempts
    assert_equal [ 429, 503 ], honoured.retry_policy.retry_on
    assert_match KEY_FORM, honoured.header("Idempotency-Key")
  end

  def test_an_app_executor_never_probes_and_its_errors_carry_the_key
    executor = ScriptedExecutor.new(executor_reply(status: 500, body: {}))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)

    error = assert_raises(Basecamp::ApiError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_equal 1, executor.requests.size, "no probe: an app executor's retries are its own"
    assert_equal executor.requests.first.header("Idempotency-Key"), error.idempotency_key
    assert_predicate account.http.idempotency, :unknown?
  end

  def test_an_app_executors_network_error_on_a_create_is_not_retryable
    executor = ->(_request) { raise Basecamp::Executor::Timeout, "gave up" }
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)

    error = assert_raises(Basecamp::NetworkError) { account.todos.create(todolist_id: 9, content: "x") }
    assert_match KEY_FORM, error.idempotency_key
    assert_not error.retryable?, "a blind resend duplicates on a server that doesn't honour keys"

    read = assert_raises(Basecamp::NetworkError) { account.projects.get(project_id: 1) }
    assert_predicate read, :retryable?, "only a keyed create's"
  end

  def test_an_app_executor_is_handed_one_keyless_resend_of_a_refused_minted_key
    refusal = executor_reply(status: 400, body: outcome_unknown_body("idempotency_unsupported"), headers: HONOURED)
    executor = ScriptedExecutor.new(refusal, executor_reply(status: 201, body: TODO))
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    account.todos.create(todolist_id: 9, content: "x")
    keyed, keyless = executor.requests

    assert_match KEY_FORM, keyed.header("Idempotency-Key")
    assert_nil keyless.header("Idempotency-Key")
    assert_not keyless.idempotent
    assert_equal 1, keyless.retry_policy.max_attempts
  end

  def test_an_app_executors_revalidated_2xx_does_not_withdraw_support
    reply = Basecamp::ExecutorResponse.new(status: 200, headers: { "Content-Type" => "application/json" },
      body: PROJECT.to_json, not_modified: true)
    executor = ScriptedExecutor.new(executor_reply(headers: HONOURED), reply, executor_reply)
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    2.times { account.projects.get(project_id: 1) }

    assert_predicate account.http.idempotency, :honoured?
    account.projects.get(project_id: 1)

    assert_equal :not_honoured, account.http.idempotency.state, "the control: a 2xx from the origin withdraws"
  end

  def test_an_app_executors_write_flagged_not_modified_still_withdraws_support
    # not_modified counts on a GET answered 2xx only: on a create's 201 the
    # flag is the executor's mistake, and the 2xx without the header withdraws.
    flagged = Basecamp::ExecutorResponse.new(status: 201, headers: { "Content-Type" => "application/json" },
      body: TODO.to_json, not_modified: true)
    executor = ScriptedExecutor.new(executor_reply(headers: HONOURED), flagged)
    account = Basecamp::Client.new(config: fast_config, executor: executor).for_account(ACCOUNT_ID)
    account.projects.get(project_id: 1)

    assert_predicate account.http.idempotency, :honoured?
    account.todos.create(todolist_id: 9, content: "x")

    assert_equal :not_honoured, account.http.idempotency.state
  end

  # An app executor's answer it reports from another origin (a redirect it
  # followed) is neither captured, read for support, nor judged fresh.
  def test_an_app_executors_answer_from_another_origin_is_not_read_or_judged
    claims = { "Fresh-After" => "v1.foreign", "Freshness" => "fresh" }
    foreign = Basecamp::ExecutorResponse.new(status: 200, body: PROJECT.to_json,
      url: "https://elsewhere.example/1/projects/1.json",
      headers: { "Content-Type" => "application/json" }.merge(claims).merge(HONOURED))
    account = Basecamp::Client.new(config: fast_config, executor: ScriptedExecutor.new(foreign)).for_account(ACCOUNT_ID)

    error = assert_raises(Basecamp::NotConfirmedError) do
      account.projects.get(project_id: 1, request_options: Basecamp::RequestOptions.new(freshness: :require))
    end
    assert_equal "unknown", error.freshness
    assert_empty account.fresh_after.tokens
    assert_predicate account.http.idempotency, :unknown?

    here = Basecamp::ExecutorResponse.new(status: 200, body: PROJECT.to_json, url: project_url,
      headers: { "Content-Type" => "application/json" }.merge(claims).merge(HONOURED))
    control = Basecamp::Client.new(config: fast_config, executor: ScriptedExecutor.new(here)).for_account(ACCOUNT_ID)
    control.projects.get(project_id: 1, request_options: Basecamp::RequestOptions.new(freshness: :require))

    assert_equal %w[v1.foreign], control.fresh_after.tokens, "the control: the API origin's answer is read"
    assert_predicate control.http.idempotency, :honoured?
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

  def test_a_wrapped_default_executor_retries_an_honoured_create_with_its_key
    default = Basecamp::DefaultExecutor.new(config: fast_config, token_provider: token_provider)
    account = Basecamp::Client.new(config: fast_config, executor: default).for_account(ACCOUNT_ID)
    stub_replies(:post, todos_url, { status: 201, body: TODO, headers: HONOURED },
      { status: 409, body: outcome_unknown_body("idempotency_in_progress"), headers: HONOURED },
      { status: 201, body: TODO })
    2.times { account.todos.create(todolist_id: 9, content: "x") }

    assert_equal 3, @sent.size
    assert_equal sent_header(1, "Idempotency-Key"), sent_header(2, "Idempotency-Key")
    assert_nil sent_header(1, "Fresh-After"), "the wrapped executor adds nothing of its own"
  end

  # A wrapper may hand the default executor a configure the client could not
  # take: it is held to the key as the client's own stack is.
  def wrapped_default_client(hook)
    default = Basecamp::DefaultExecutor.new(config: fast_config, token_provider: token_provider)
    wrapper = ->(request) { default.call(request.with(request_options: Basecamp::RequestOptions.new(configure: hook))) }
    Basecamp::Client.new(config: fast_config, executor: wrapper).tap do |client|
      client.http.idempotency.observe(200, Faraday::Utils::Headers.new.update(HONOURED))
    end
  end

  def test_a_wrapped_default_executors_configure_that_changes_the_key_is_refused_and_nothing_is_sent
    KEY_HOOKS.each do |label, hook|
      WebMock.reset!
      @sent.clear
      stub_replies(:post, todos_url, { status: 201, body: TODO })

      error = assert_raises(Basecamp::UsageError, label) do
        wrapped_default_client(hook).for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")
      end
      assert_match KEY_REFUSAL, error.message
      assert_empty @sent, "#{label}: no POST reached the transport"
    end
  end

  def test_a_wrapped_default_executors_retry_whose_configure_changed_its_key_is_refused_and_not_sent
    KEY_HOOKS.each do |label, change|
      WebMock.reset!
      @sent.clear
      attempts = 0
      hook = lambda do |req|
        attempts += 1
        change.call(req) if attempts > 1
      end
      stub_replies(:post, todos_url, { status: 503, body: {} }, { status: 201, body: TODO })

      error = assert_raises(Basecamp::UsageError, label) do
        wrapped_default_client(hook).for_account(ACCOUNT_ID).todos.create(todolist_id: 9, content: "x")
      end
      assert_match KEY_REFUSAL, error.message
      assert_equal 2, attempts, label
      assert_equal 1, @sent.size, "#{label}: exactly one POST reached the transport"
    end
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
