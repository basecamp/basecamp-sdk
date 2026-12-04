# frozen_string_literal: true

require "test_helper"
require "socket"

# SPEC §13 "Redirect Handling": a redirect that leaves the API origin carries
# no credential. The default stack (Faraday with no redirect middleware) does
# not follow a redirect of an API request at all: the 3xx surfaces, so the
# foreign origin never sees a request, let alone the strategy's Cookie, the
# bearer token or a caller's request-option header. The 3xx is the call's
# SPEC §6 error, on the default stack and under an app executor alike.
class RedirectTest < Minitest::Test
  # Answers every request with +reply+ and records each request's header lines.
  class Origin
    attr_reader :requests, :port

    def initialize(&reply)
      @reply = reply
      @requests = Queue.new
      @server = TCPServer.new("127.0.0.1", 0)
      @port = @server.addr[1]
      @thread = Thread.new { loop { serve(@server.accept) } }
    end

    def url
      "http://127.0.0.1:#{@port}"
    end

    def seen
      Array.new(@requests.size) { @requests.pop }
    end

    def stop
      @thread.kill
      @server.close
    end

    private
      def serve(socket)
        line = socket.gets.to_s
        headers = {}
        while (header = socket.gets) && header != "\r\n"
          name, value = header.split(":", 2)
          headers[name.downcase] = value.to_s.strip
        end
        @requests << { line: line.strip, headers: headers }
        socket.write(@reply.call)
      ensure
        socket.close
      end
  end

  class CookieAndBearer
    include Basecamp::AuthStrategy

    def authenticate(headers)
      headers["Cookie"] = "session=secret-cookie"
      headers["Authorization"] = "Bearer secret-token"
    end
  end

  # nil normally; a mutation run sets it to prove the test sees a leak.
  class << self
    attr_accessor :faraday_hook
  end

  def setup
    WebMock.disable!
    @foreign = Origin.new { "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}" }
    location = "#{@foreign.url}/elsewhere"
    @api = Origin.new { "HTTP/1.1 302 Found\r\nLocation: #{location}\r\nContent-Length: 0\r\n\r\n" }
  end

  def teardown
    @api.stop
    @foreign.stop
    WebMock.enable!
  end

  def test_a_cross_origin_redirect_of_an_api_get_carries_no_credential
    config = Basecamp::Config.new(base_url: @api.url, max_retries: 1, timeout: 5)
    client = Basecamp::Client.new(config: config, auth_strategy: CookieAndBearer.new, faraday: self.class.faraday_hook)
    options = Basecamp::RequestOptions.new(headers: { "X-Caller-Secret" => "caller-value" })

    outcome = begin
      client.for_account("1").projects.get(project_id: 1, request_options: options)
    rescue StandardError => e
      e
    end

    api_seen = @api.seen
    assert_equal 1, api_seen.size, "the API origin should see the request once"
    assert_equal "session=secret-cookie", api_seen.first[:headers]["cookie"], "the strategy's Cookie reaches the API"
    assert_equal "caller-value", api_seen.first[:headers]["x-caller-secret"]

    foreign_seen = @foreign.seen
    leaked = foreign_seen.flat_map do |request|
      request[:headers].slice("cookie", "authorization", "x-caller-secret").map { |name, value| "#{name}: #{value}" }
    end
    assert_empty leaked, "the foreign origin saw a credential"
    assert_empty foreign_seen, "the default stack does not follow a cross-origin redirect of an API request"
    assert_instance_of Basecamp::ApiError, outcome, "the 3xx surfaces as its SPEC §6 error, not a decode failure"
    assert_equal 302, outcome.http_status
  end

  def test_a_redirect_of_an_api_get_under_an_app_executor_is_its_mapped_error
    config = Basecamp::Config.new(base_url: @api.url, max_retries: 1, timeout: 5)
    executor = lambda do |_request|
      Basecamp::ExecutorResponse.new(status: 302, headers: { "Location" => "#{@foreign.url}/elsewhere" }, body: "")
    end
    client = Basecamp::Client.new(config: config, executor: executor)

    error = assert_raises(Basecamp::ApiError) { client.for_account("1").projects.get(project_id: 1) }
    assert_equal 302, error.http_status
  end

  def test_the_default_executor_hands_a_redirect_back_as_the_response
    config = Basecamp::Config.new(base_url: @api.url, max_retries: 1, timeout: 5)
    executor = Basecamp::DefaultExecutor.new(config: config, auth_strategy: CookieAndBearer.new)

    response = executor.call(Basecamp::ExecutorRequest.new(method: "GET", url: "#{@api.url}/1/projects/1.json",
      operation_id: "GetProject", idempotent: true, headers: { "Accept" => "application/json" }))

    assert_equal 302, response.status
    assert_equal "#{@foreign.url}/elsewhere", response.headers["Location"]
    assert_empty @foreign.seen
  end

  def test_a_304_on_an_api_get_is_api_error_on_both_paths
    not_modified = Origin.new { "HTTP/1.1 304 Not Modified\r\nETag: \"x\"\r\n\r\n" }
    config = Basecamp::Config.new(base_url: not_modified.url, max_retries: 1, timeout: 5)
    default = Basecamp::Client.new(config: config, auth_strategy: CookieAndBearer.new)
    app = Basecamp::Client.new(config: config, executor: ->(_request) { Basecamp::ExecutorResponse.new(status: 304, headers: {}, body: "") })

    [ default, app ].each do |client|
      error = assert_raises(Basecamp::ApiError) { client.for_account("1").projects.get(project_id: 1) }
      assert_equal 304, error.http_status
    end
  ensure
    not_modified&.stop
  end
end
