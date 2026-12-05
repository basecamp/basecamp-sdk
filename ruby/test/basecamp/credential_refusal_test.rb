# frozen_string_literal: true

require "test_helper"

# A credential the transport cannot send must not reach the error. Net::HTTP
# refuses a header value carrying CR or LF with an ArgumentError that quotes
# the whole value ("header Authorization has field value \"Bearer x\\n…\""),
# so a token or a strategy's cookie read with a stray newline reached the
# caller and the hooks whole. The SDK refuses it first, as an auth error that
# names no value, keeps no cause and sends nothing (SPEC §12, "The secrets are
# a closed set"). The check runs before Net::HTTP builds the request, so the
# WebMock stubs below only count what was sent.
class CredentialRefusalTest < Minitest::Test
  include TestHelpers

  SECRET = "SECRETVALUE"
  URL = "#{TestHelpers::BASE_URL}/999/projects.json"
  MESSAGE = "auth strategy set a header that is not a valid header value"

  class CookieStrategy
    include Basecamp::AuthStrategy

    def initialize(value) = @value = value
    def authenticate(headers) = headers["Cookie"] = @value
  end

  class Provider
    include Basecamp::TokenProvider

    attr_reader :refreshes

    def initialize(token, refreshable: false)
      @token = token
      @refreshable = refreshable
      @refreshes = 0
    end

    def access_token = @token.respond_to?(:call) ? @token.call : @token
    def refreshable? = @refreshable
    def refresh = (@refreshes += 1) && true
  end

  class Recorder
    include Basecamp::Hooks

    attr_reader :seen

    def initialize = @seen = []
    def on_request_end(_info, result) = @seen << result.error
    def on_operation_end(_info, result) = @seen << result.error
  end

  def config
    Basecamp::Config.new(base_url: base_url, timeout: 5, max_retries: 2, base_delay: 0.001)
  end

  def renderings(error)
    out = []
    seen = {}.compare_by_identity
    while error && !seen[error]
      seen[error] = true
      out << error.message << error.inspect << error.full_message(highlight: false) << error.backtrace.to_a.join("\n")
      out << error.hint.to_s if error.respond_to?(:hint)
      error = Exception.instance_method(:cause).bind_call(error)
    end
    out.join("\n")
  end

  def assert_refused(error)
    assert_kind_of Basecamp::AuthError, error
    assert_equal MESSAGE, error.message
    assert_nil error.http_status, "nothing was sent, so there is no status to report"
    assert_nil Exception.instance_method(:cause).bind_call(error), "the refusal keeps no cause"
    assert_not_includes renderings(error), SECRET
  end

  def strategies
    {
      "bearer LF" => { token_provider: Provider.new("x\n#{SECRET}") },
      "bearer CR" => { token_provider: Provider.new("x\r#{SECRET}") },
      "bearer NUL" => { token_provider: Provider.new("x\0#{SECRET}") },
      "cookie CRLF" => { auth_strategy: CookieStrategy.new("session=x\r\n#{SECRET}") }
    }
  end

  def test_a_credential_the_transport_refuses_is_refused_without_its_value
    strategies.each do |name, auth|
      WebMock.reset!
      stub = stub_request(:get, URL).to_return(status: 200, body: "[]", headers: { "Content-Type" => "application/json" })
      hooks = Recorder.new
      client = Basecamp::Client.new(config: config, hooks: hooks, **auth)

      error = assert_raises(Exception, name) { client.for_account("999").projects.list.to_a }

      assert_refused error
      hooks.seen.compact.each { |seen| assert_not_includes renderings(seen), SECRET, "#{name}: a hook saw the credential" }
      assert_not_requested stub
    end
  end

  def test_a_refused_credential_is_not_refreshed_and_replayed
    stub = stub_request(:get, URL).to_return(status: 200, body: "[]")
    provider = Provider.new("x\n#{SECRET}", refreshable: true)
    client = Basecamp::Client.new(config: config, token_provider: provider)

    error = assert_raises(Exception) { client.for_account("999").projects.list.to_a }

    assert_refused error
    assert_equal 0, provider.refreshes
    assert_not_requested stub
  end

  def test_a_credential_the_default_executor_would_send_is_refused_too
    stub = stub_request(:get, URL).to_return(status: 200, body: "[]")
    executor = Basecamp::DefaultExecutor.new(config: config, token_provider: Provider.new("x\n#{SECRET}"))
    client = Basecamp::Client.new(config: config, executor: executor)

    error = assert_raises(Exception) { client.for_account("999").projects.list.to_a }

    assert_refused error
    assert_not_requested stub
  end

  # A value the strategy appends to in place is judged too, not only one it
  # replaces: an executor request's headers are the caller's own strings.
  def test_a_value_changed_in_place_is_refused_too
    stub = stub_request(:get, URL).to_return(status: 200, body: "[]")
    appending = Class.new do
      include Basecamp::AuthStrategy

      def authenticate(headers) = headers["Cookie"] << "; session=x\n#{SECRET}"
    end
    executor = Basecamp::DefaultExecutor.new(config: config, auth_strategy: appending.new)

    error = assert_raises(Exception) do
      executor.call(Basecamp::ExecutorRequest.new(method: "GET", url: URL, headers: { "Cookie" => +"a=b" }))
    end

    assert_refused error
    assert_not_requested stub
  end

  # Only a header value the transport refuses becomes the auth error: what a
  # provider raises on its own reaches the caller as it was.
  def test_a_providers_own_failure_passes_through
    failing = Class.new(StandardError)
    client = Basecamp::Client.new(config: config, token_provider: Provider.new(-> { raise failing, "provider failed" }))

    error = assert_raises(failing) { client.for_account("999").projects.list.to_a }

    assert_equal "provider failed", error.message
  end

  # Faraday's own whitespace handling is untouched: a value whose ends carry a
  # space or tab is sent as it was.
  def test_a_sendable_credential_is_sent
    stub = stub_request(:get, URL).with(headers: { "Authorization" => "Bearer abc" }).to_return(status: 200, body: "[]",
      headers: { "Content-Type" => "application/json" })
    client = Basecamp::Client.new(config: config, token_provider: Provider.new("abc"))

    assert_equal [], client.for_account("999").projects.list.to_a
    assert_requested stub
  end
end
