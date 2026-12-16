# frozen_string_literal: true

require "test_helper"

# Retry-After ceiling (parity with fizzy-sdk): a parsed Retry-After up to
# RETRY_AFTER_CEILING_SECONDS is waited out exactly; one past it is not slept
# and not resent. The response comes back as the error its status maps to,
# carrying the server's value. The sleeper records instead of sleeping, so on
# code without the ceiling these fail on the request count rather than hang.
class RetryAfterCeilingTest < Minitest::Test
  include TestHelpers

  URL = "#{TestHelpers::BASE_URL}/test.json".freeze
  HOP1_URL = "#{TestHelpers::BASE_URL}/12345/attachments/abc/download/file.txt".freeze
  SATURATED = Basecamp::Http::MAX_RETRY_AFTER_SECONDS

  class RetryRecorder < Basecamp::NoopHooks
    attr_reader :retries

    def initialize
      @retries = []
    end

    def on_retry(_info, attempt, _error, delay)
      @retries << [ attempt, delay ]
    end
  end

  def setup
    @delays = []
    @hooks = RetryRecorder.new
    @http = record_sleeps(Basecamp::Http.new(config: fast_config, token_provider: token_provider, hooks: @hooks))
  end

  def fast_config
    Basecamp::Config.new(base_url: base_url, timeout: 5, max_retries: 3, base_delay: 0.001, max_jitter: 0.0)
  end

  def record_sleeps(http)
    delays = @delays
    http.define_singleton_method(:sleep) { |delay| delays << delay }
    http
  end

  def stub_status(status, retry_after, url: URL)
    stub_request(:get, url)
      .to_return(status: status, body: "{}", headers: { "Retry-After" => retry_after })
      .then.to_return(status: 200, body: '{"ok": true}')
  end

  def test_ceiling_is_sixty_seconds
    assert_equal 60, Basecamp::Http::RETRY_AFTER_CEILING_SECONDS
  end

  def test_429_past_the_ceiling_returns_rate_limit_error_without_waiting
    stub_status(429, "86400")

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    error = assert_raises(Basecamp::RateLimitError) { @http.get("/test.json") }

    assert_equal 86_400, error.retry_after
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 5
    assert_empty @delays
    assert_empty @hooks.retries, "no retry happens, so on_retry must not fire"
    assert_requested(:get, URL, times: 1)
  end

  def test_503_past_the_ceiling_returns_api_error_without_waiting
    stub_status(503, "86400")

    error = assert_raises(Basecamp::ApiError) { @http.get("/test.json") }

    assert_not error.is_a?(Basecamp::RateLimitError), "a 503 is not a rate limit"
    assert_equal Basecamp::ErrorCode::API, error.code
    assert_equal 503, error.http_status
    assert_equal 86_400, error.retry_after
    assert_empty @delays
    assert_requested(:get, URL, times: 1)
  end

  def test_saturated_deltas_return_without_waiting
    [ "99999999999", "1#{"0" * 24}" ].each do |value|
      WebMock.reset!
      stub_status(429, value)

      error = assert_raises(Basecamp::RateLimitError, value) { @http.get("/test.json") }

      assert_equal SATURATED, error.retry_after, value
      assert_requested(:get, URL, times: 1)
    end
    assert_empty @delays
  end

  def test_far_future_http_date_returns_without_waiting
    stub_status(429, "Fri, 31 Dec 9999 23:59:59 GMT")

    error = assert_raises(Basecamp::RateLimitError) { @http.get("/test.json") }

    assert_equal SATURATED, error.retry_after
    assert_empty @delays
    assert_requested(:get, URL, times: 1)
  end

  def test_sixty_seconds_is_waited_out
    stub_status(429, "60")

    assert_equal 200, @http.get("/test.json").status
    assert_equal [ 60 ], @delays
    assert_equal [ [ 2, 60 ] ], @hooks.retries
    assert_requested(:get, URL, times: 2)
  end

  def test_sixty_one_seconds_is_not
    stub_status(429, "61")

    error = assert_raises(Basecamp::RateLimitError) { @http.get("/test.json") }

    assert_equal 61, error.retry_after
    assert_empty @delays
    assert_requested(:get, URL, times: 1)
  end

  def test_a_generated_operation_returns_without_waiting
    client = create_client(config: fast_config)
    record_sleeps(client.instance_variable_get(:@http))
    stub_status(429, "86400", url: %r{/12345/projects/1\.json})

    error = assert_raises(Basecamp::RateLimitError) { client.for_account(account_id).projects.get(project_id: 1) }

    assert_equal 86_400, error.retry_after
    assert_empty @delays
    assert_requested(:get, %r{/12345/projects/1\.json}, times: 1)
  end

  def test_download_url_hop1_returns_without_waiting
    client = create_client(config: fast_config)
    record_sleeps(client.instance_variable_get(:@http))
    stub_status(429, "86400", url: HOP1_URL)

    error = assert_raises(Basecamp::RateLimitError) { client.for_account(account_id).download_url(HOP1_URL) }

    assert_equal 86_400, error.retry_after
    assert_empty @delays
    assert_requested(:get, HOP1_URL, times: 1)
  end

  def test_default_executor_returns_without_waiting
    inner = Basecamp::DefaultExecutor.new(config: fast_config, token_provider: token_provider)
    record_sleeps(inner.instance_variable_get(:@http))
    client = Basecamp::Client.new(config: fast_config, executor: ->(request) { inner.call(request) })
    stub_status(429, "86400", url: %r{/12345/projects/1\.json})

    error = assert_raises(Basecamp::RateLimitError) { client.for_account(account_id).projects.get(project_id: 1) }

    assert_equal 86_400, error.retry_after
    assert_empty @delays
    assert_requested(:get, %r{/12345/projects/1\.json}, times: 1)
  end
end
