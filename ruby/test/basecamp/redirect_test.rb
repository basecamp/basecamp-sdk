# frozen_string_literal: true

require "test_helper"
require "socket"

# SPEC §13 "Redirect Handling": a redirect that leaves the API origin carries
# no credential. The default stack (Faraday with no redirect middleware) does
# not follow a redirect of an API request at all: the 3xx surfaces, so the
# foreign origin never sees a request, let alone the strategy's Cookie, the
# bearer token or a caller's request-option header.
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
    # The 302 comes back unfollowed; today its empty body then fails the
    # JSON decode rather than mapping through SPEC §6 (reported separately).
    assert_kind_of StandardError, outcome, "the 3xx surfaces rather than being followed"
  end
end
