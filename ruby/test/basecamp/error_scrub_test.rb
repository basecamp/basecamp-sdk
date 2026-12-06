# frozen_string_literal: true

require "test_helper"
require "faraday"

# The SDK's errors must not carry the credential the request was sent with.
# Faraday's raise_error middleware builds its status errors from the request
# env, Authorization header and body included, and Faraday::Error#inspect
# renders that env; an app that logs or reports the SDK's error (Sentry and
# the like walk #cause, a debugger walks the ivars) would publish the token.
# Each case below raises through the real Faraday stack against a WebMock
# stub and then walks everything reachable from the raised error: message,
# inspect, full_message, backtrace, its #cause and Ruby's own cause, and every
# instance variable, recursively.
class ErrorScrubTest < Minitest::Test
  include TestHelpers

  # Low-entropy on purpose: these are sentinels, and a secret scanner flags a
  # random-looking literal assigned to a name like TOKEN.
  TOKEN = "bearerbearerbearerbearer"
  REFRESH_TOKEN = "refreshrefreshrefresh"
  CLIENT_SECRET = "secretsecretsecretsecret"
  SECRETS = [ TOKEN, REFRESH_TOKEN, CLIENT_SECRET ].freeze
  URL = "#{TestHelpers::BASE_URL}/thing.json"

  class Refreshing
    include Basecamp::TokenProvider

    def access_token = TOKEN
    def refreshable? = true
    def refresh = true
  end

  # A transport failure that carries the request env, as an adapter or an
  # app middleware installed through the faraday: seam may raise it.
  class EnvCarryingFailure < Faraday::Middleware
    def call(env)
      raise Faraday::ConnectionFailed.new("refused", { status: nil, request: { headers: env.request_headers.to_h,
        body: env.request_body, url: env.url } })
    end
  end

  # A transport failure wrapping an error raised while a request-bearing one
  # was being rescued: the wrapped error's own cause holds the request.
  class NestedFailure < Faraday::Middleware
    def call(env)
      raise Faraday::ConnectionFailed.new("inner", { status: nil, request: { headers: env.request_headers.to_h } })
    rescue Faraday::ConnectionFailed
      begin
        raise IOError, "reset"
      rescue IOError => e
        raise Faraday::ConnectionFailed, e
      end
    end
  end

  def static
    Basecamp::StaticTokenProvider.new(TOKEN)
  end

  def http(provider: static, max_retries: 1, faraday: nil)
    Basecamp::Http.new(config: Basecamp::Config.new(base_url: base_url, timeout: 5, max_retries: max_retries,
      base_delay: 0.001), token_provider: provider, faraday: faraday)
  end

  def json(status, body = "{}")
    { status: status, body: body, headers: { "Content-Type" => "application/json" } }
  end

  # -- the walk --

  CAUSE = Exception.instance_method(:cause)

  def leaks(root)
    found = []
    seen = {}.compare_by_identity
    stack = [ [ root, "error" ] ]
    until stack.empty?
      obj, path = stack.pop
      next if obj.nil? || obj == true || obj == false || obj.is_a?(Numeric) || obj.is_a?(Symbol) || obj.is_a?(Module)
      next if seen.key?(obj)

      seen[obj] = true
      case obj
      when String
        SECRETS.each { |s| found << "#{path} contains #{s}" if obj.b.include?(s.b) }
        next
      when Exception
        stack << [ obj.message.to_s, "#{path}.message" ]
        stack << [ obj.inspect, "#{path}.inspect" ]
        stack << [ obj.full_message(highlight: false), "#{path}.full_message" ]
        stack << [ obj.detailed_message(highlight: false), "#{path}.detailed_message" ]
        stack << [ Array(obj.backtrace).join("\n"), "#{path}.backtrace" ]
        stack << [ obj.cause, "#{path}.cause" ]
        stack << [ CAUSE.bind_call(obj), "#{path}.(ruby cause)" ]
      when Hash
        obj.each_with_index { |(k, v), i| stack << [ k, "#{path}{key #{i}}" ] << [ v, "#{path}[#{k.inspect}]" ] }
      when Array
        obj.each_with_index { |v, i| stack << [ v, "#{path}[#{i}]" ] }
      when Struct
        obj.to_a.each_with_index { |v, i| stack << [ v, "#{path}.#{obj.members[i]}" ] }
      end
      stack << [ obj.to_s, "#{path}.to_s" ] if obj.is_a?(URI::Generic)
      obj.instance_variables.each { |iv| stack << [ obj.instance_variable_get(iv), "#{path}.#{iv}" ] }
    end
    found
  end

  def assert_scrubbed(error_class = Basecamp::Error, &block)
    error = assert_raises(error_class, &block)
    assert_empty leaks(error), "#{error.class}: #{error.message}"
    error
  end

  # The walk itself must see the leak it is for: a raw Faraday status error
  # holds the token, so the test cannot pass for want of looking.
  def test_the_walk_finds_the_token_in_a_faraday_status_error
    stub_request(:get, URL).to_return(json(404))
    conn = Faraday.new { |f| f.response :raise_error }
    error = assert_raises(Faraday::ResourceNotFound) { conn.get(URL, nil, "Authorization" => "Bearer #{TOKEN}") }

    assert_not_empty leaks(error)
  end

  # -- status errors --

  def test_get_status_errors
    { 400 => Basecamp::ValidationError, 403 => Basecamp::ForbiddenError, 404 => Basecamp::NotFoundError,
      422 => Basecamp::ValidationError, 429 => Basecamp::RateLimitError, 500 => Basecamp::ApiError }.each do |status, klass|
      stub_request(:get, URL).to_return(json(status))
      assert_scrubbed(klass) { http.get("/thing.json") }
    end
  end

  def test_get_401_without_refresh
    stub_request(:get, URL).to_return(json(401))
    assert_scrubbed(Basecamp::AuthError) { http.get("/thing.json") }
  end

  def test_get_401_refreshed_then_failing_again
    stub_request(:get, URL).to_return(json(401)).then.to_return(json(404))
    assert_scrubbed(Basecamp::NotFoundError) { http(provider: Refreshing.new, max_retries: 3).get("/thing.json") }
  end

  def test_mutations
    %i[post put].each do |verb|
      stub_request(verb, URL).to_return(json(422))
      assert_scrubbed(Basecamp::ValidationError) { http.public_send(verb, "/thing.json", body: { a: 1 }) }
    end
    stub_request(:delete, URL).to_return(json(404))
    assert_scrubbed(Basecamp::NotFoundError) { http.delete("/thing.json") }
  end

  # The replay after a refreshed 401 runs while the first 401 is being
  # rescued, so whatever the replay raises takes that 401 as its cause.
  def test_mutation_replayed_after_refresh
    stub_request(:post, URL).to_return(json(401)).then.to_return(json(403))
    assert_scrubbed(Basecamp::ForbiddenError) { http(provider: Refreshing.new).post("/thing.json", body: { a: 1 }) }
  end

  def test_raw_bodies
    %i[post_raw put_raw].each do |verb|
      stub_request(verb.to_s.delete_suffix("_raw").to_sym, URL).to_return(json(404))
      assert_scrubbed(Basecamp::NotFoundError) do
        http.public_send(verb, "/thing.json", body: "bytes #{TOKEN}"[0, 5], content_type: "application/octet-stream")
      end
    end
  end

  def test_raw_body_replayed_after_refresh
    stub_request(:post, URL).to_return(json(401)).then.to_return(json(500))
    assert_scrubbed(Basecamp::ApiError) do
      http(provider: Refreshing.new).post_raw("/thing.json", body: "bytes", content_type: "application/octet-stream")
    end
  end

  def test_paginated_read
    stub_request(:get, URL).to_return(json(404))
    assert_scrubbed(Basecamp::NotFoundError) { http.paginate("/thing.json").to_a }
  end

  def test_redirect
    stub_request(:get, URL).to_return(status: 302, headers: { "Location" => "https://elsewhere.example/x" })
    assert_scrubbed(Basecamp::ApiError) { http.get("/thing.json") }
  end

  # -- transport failures --

  def test_transport_failures
    [ Faraday::ConnectionFailed.new("refused"), Net::ReadTimeout, Faraday::SSLError.new("bad cert") ].each do |failure|
      stub_request(:get, URL).to_raise(failure)
      assert_scrubbed(Basecamp::NetworkError) { http.get("/thing.json") }
      stub_request(:post, URL).to_raise(failure)
      assert_scrubbed(Basecamp::NetworkError) { http.post("/thing.json", body: { a: 1 }) }
      assert_scrubbed(Basecamp::NetworkError) do
        http.post_raw("/thing.json", body: "bytes", content_type: "application/octet-stream")
      end
    end
  end

  def test_transport_failure_carrying_the_request
    inject = ->(f) { f.use EnvCarryingFailure }
    error = assert_scrubbed(Basecamp::NetworkError) { http(faraday: inject).get("/thing.json") }
    assert_kind_of Faraday::ConnectionFailed, error.cause, "the cause keeps its class"
    assert_equal "refused", error.cause.message, "and its message"
    assert_nil error.cause.response
    assert_scrubbed(Basecamp::NetworkError) do
      http(faraday: inject).post_raw("/thing.json", body: "bytes", content_type: "application/octet-stream")
    end
    assert_scrubbed(Basecamp::NetworkError) { http(faraday: inject).post("/thing.json", body: { a: 1 }) }
  end

  def test_transport_failure_wrapping_a_request_bearing_chain
    error = assert_scrubbed(Basecamp::NetworkError) { http(faraday: ->(f) { f.use NestedFailure }).get("/thing.json") }
    assert_kind_of Faraday::ConnectionFailed, error.cause
    assert_equal "reset", error.cause.message
  end

  # -- through a client, and through the default executor --

  def test_client_service_call
    stub_request(:get, "#{base_url}/#{account_id}/projects/1.json").to_return(json(404))
    client = Basecamp::Client.new(config: config, token_provider: static).for_account(account_id)
    assert_scrubbed(Basecamp::NotFoundError) { client.projects.get(project_id: 1) }
  end

  def test_default_executor
    stub_request(:get, "#{base_url}/#{account_id}/projects/1.json").to_return(json(404))
    executor = Basecamp::DefaultExecutor.new(config: config, token_provider: static)
    client = Basecamp::Client.new(config: config, executor: executor).for_account(account_id)
    assert_scrubbed(Basecamp::NotFoundError) { client.projects.get(project_id: 1) }

    inject = ->(f) { f.use EnvCarryingFailure }
    executor = Basecamp::DefaultExecutor.new(config: config, token_provider: static, faraday: inject)
    client = Basecamp::Client.new(config: config, executor: executor).for_account(account_id)
    assert_scrubbed(Basecamp::NetworkError) { client.projects.get(project_id: 1) }
  end

  # -- the token endpoint --

  # An adapter that fails with the request env attached: the injected-client
  # lane accepts an adapter-only stack, and the env carries the token form.
  class EnvCarryingAdapter < Faraday::Adapter
    def call(env)
      super
      raise Faraday::ConnectionFailed.new("refused", { status: nil, request: { body: env.request_body } })
    end
  end

  def test_token_exchange_failure_through_an_injected_connection
    conn = Faraday.new { |f| f.adapter EnvCarryingAdapter }
    exchange = Basecamp::Oauth::Exchange.new(http_client: conn)
    request = Basecamp::Oauth::RefreshRequest.new(token_endpoint: "https://launchpad.37signals.com/authorization/token",
      refresh_token: REFRESH_TOKEN, client_id: "id", client_secret: CLIENT_SECRET)
    error = assert_scrubbed(Basecamp::Oauth::OauthError) { exchange.refresh(request) }
    assert_kind_of Faraday::ConnectionFailed, error.cause
  end

  def test_token_refresh_failure
    provider = Basecamp::OauthTokenProvider.new(access_token: TOKEN, client_id: "id", client_secret: CLIENT_SECRET,
      refresh_token: REFRESH_TOKEN)
    stub_request(:post, Basecamp::OauthTokenProvider::TOKEN_URL).to_raise(Errno::ECONNREFUSED)
    assert_scrubbed(Basecamp::NetworkError) { provider.refresh }
  end
end
