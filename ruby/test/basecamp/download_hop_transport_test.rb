# frozen_string_literal: true

require "test_helper"
require "faraday"

# SPEC §14 "Hop Transports": hop 2 (the signed storage URL) runs on the
# caller's connection layer alone. The adapter, proxy and TLS settings the
# app gave the faraday: seam carry it; the middleware, default headers and
# request options it added do not, and the SDK's configured timeout bounds it.
class DownloadHopTransportTest < Minitest::Test
  STORAGE = "https://storage.example.com"
  HOP1 = "#{TestHelpers::BASE_URL}/#{TestHelpers::ACCOUNT_ID}/blobs/abc/download/file.pdf"

  # An adapter configured with positional args, keyword args and a block, all
  # three of which must reach hop 2's copy. It answers hop 1 from the API host
  # with a redirect to whatever Location the test names, and hop 2 with the file.
  class RecordingAdapter < Faraday::Adapter
    def initialize(app = nil, log = nil, location: nil, &block)
      super(app, {}, &block)
      @log = log
      @location = location
    end

    def call(env)
      super
      @config_block&.call(@log)
      @log[:envs] << env
      raise Faraday::ConnectionFailed, "boom #{env.url}" if @log[:fail_hop2] && env.url.host != "3.basecampapi.com"

      if env.url.host == "3.basecampapi.com"
        save_response(env, 302, "", { "Location" => @location })
      else
        save_response(env, 200, "PDF", { "Content-Type" => "application/pdf", "Content-Length" => "3" })
      end
      @app.call(env)
    end
  end

  # Stands for an app's auth layer: request-level, so it must never see hop 2.
  class StampAuth < Faraday::Middleware
    def on_request(env)
      env.request_headers["X-App-Auth"] = "app-secret"
    end
  end

  def setup
    @log = { envs: [], blocks: 0 }
    @seam_calls = 0
  end

  def account(location: "#{STORAGE}/signed/file.pdf?sig=abc", &extra)
    log = @log
    seam = lambda do |f|
      @seam_calls += 1
      f.use StampAuth
      f.headers["X-Default"] = "app-default"
      f.options.timeout = 99
      f.options.open_timeout = 98
      extra&.call(f)
      f.adapter RecordingAdapter, log, location: location do |l|
        l[:blocks] += 1
      end
    end
    Basecamp::Client.new(config: config, token_provider: token_provider, faraday: seam).for_account(account_id)
  end

  def hop2_env
    envs = @log[:envs].reject { |env| env.url.host == "3.basecampapi.com" }
    assert_equal 1, envs.size, "hop 2 should reach the caller's adapter exactly once"
    envs.first
  end

  def hop1_env
    @log[:envs].find { |env| env.url.host == "3.basecampapi.com" }
  end

  def test_hop2_runs_on_the_callers_adapter_without_its_request_layers
    result = account.download_url(HOP1)

    assert_equal "PDF", result.body
    assert_equal "application/pdf", result.content_type
    assert_equal 3, result.content_length
    env = hop2_env
    # The adapter's block came along with its args and kwargs.
    assert_equal 2, @log[:blocks]
    assert_equal "app-secret", hop1_env.request_headers["X-App-Auth"]
    assert_equal "app-default", hop1_env.request_headers["X-Default"]
    assert_nil env.request_headers["X-App-Auth"]
    assert_nil env.request_headers["X-Default"]
    assert_nil env.request_headers["Authorization"]
    assert_equal 1, @seam_calls, "the faraday: callable must not be re-run for hop 2"
  end

  def test_hop2_is_bounded_by_the_sdk_timeout_not_the_callers
    account.download_url(HOP1)

    assert_equal 99, hop1_env.request.timeout
    assert_equal config.timeout, hop2_env.request.timeout
    assert_equal config.timeout, hop2_env.request.open_timeout
  end

  def test_hop2_carries_the_callers_ssl_options
    account { |f| f.ssl.ca_file = "/etc/app/ca.pem" }.download_url(HOP1)

    assert_equal "/etc/app/ca.pem", hop2_env.ssl.ca_file
  end

  def test_hop2_carries_a_proxy_the_caller_set
    account { |f| f.proxy = "http://proxy.internal:3128" }.download_url(HOP1)

    assert_equal "proxy.internal", hop2_env.request.proxy.uri.host
  end

  def test_hop2_carries_an_explicit_no_proxy_over_the_environment
    with_env("https_proxy" => "http://env-proxy.internal:3128", "no_proxy" => nil) do
      account { |f| f.proxy = nil }.download_url(HOP1)
    end

    assert_nil hop2_env.request.proxy
  end

  # The API host's environment proxy is not pinned onto the storage host: the
  # environment is consulted for the URL hop 2 dials, so its no_proxy holds.
  def test_hop2_resolves_the_environment_proxy_for_the_storage_host
    with_env("https_proxy" => "http://env-proxy.internal:3128", "no_proxy" => "storage.example.com") do
      account.download_url(HOP1)
    end

    assert_equal "env-proxy.internal", hop1_env.request.proxy.uri.host
    assert_nil hop2_env.request.proxy
  end

  # A signed URL's signature covers its query, so it goes out byte for byte:
  # no reordering, no collapsed repeats, no re-escaping.
  def test_hop2_sends_the_signed_query_verbatim
    query = "z=1&a=2&a=3&k=%2Fx+y&n%5Bb%5D=1&e=&X-Amz-Signature=ab%2Bcd"
    account(location: "#{STORAGE}/signed/file.pdf?#{query}").download_url(HOP1)

    assert_equal "/signed/file.pdf?#{query}", hop2_env.url.request_uri
  end

  def test_hop2_transport_failure_on_the_callers_adapter_is_scrubbed
    @log[:fail_hop2] = true
    error = assert_raises(Basecamp::NetworkError) do
      account(location: "#{STORAGE}/signed/file.pdf?X-Amz-Signature=SECRET").download_url(HOP1)
    end

    assert_equal "Download failed", error.message
    assert_no_match(/SECRET/, "#{error.message} #{error.hint}")
    assert_nil Exception.instance_method(:cause).bind(error).call
  end

  private

  def with_env(vars)
    saved = vars.keys.to_h { |k| [ k, ENV[k] ] }
    saved_upper = vars.keys.to_h { |k| [ k.upcase, ENV[k.upcase] ] }
    vars.each { |k, v| ENV[k] = v }
    vars.each_key { |k| ENV.delete(k.upcase) }
    yield
  ensure
    saved.merge(saved_upper).each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
  end
end
