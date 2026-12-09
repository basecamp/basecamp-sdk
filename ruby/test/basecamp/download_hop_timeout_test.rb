# frozen_string_literal: true

require "test_helper"
require "socket"

# SPEC §14 "Hop Transports": hop 2 (the signed storage URL) is bounded by the
# SDK's configured timeout as a no-progress bound, not a whole-request cap.
# Both cases run the transport the SDK builds by default (Faraday's net_http
# adapter, no faraday: seam) against real loopback sockets: a storage host that
# reads the request and never answers must fail within about the bound, and one
# that dribbles a body slower in total than the bound, but never idle for it,
# must succeed.
class DownloadHopTimeoutTest < Minitest::Test
  BOUND = 0.5
  SIGNED_PATH = "/signed/file.bin?X-Amz-Signature=SECRET"

  # A loopback HTTP/1.1 server handling each connection on its own thread, so
  # every connection is accepted and counted. +reply+ gets the socket once the
  # request head is read; whatever it leaves open stays open until #stop.
  class Server
    attr_reader :port

    def initialize(&reply)
      @reply = reply
      @lines = Queue.new
      @sockets = Queue.new
      @connections = 0
      @lock = Mutex.new
      @server = TCPServer.new("127.0.0.1", 0)
      @port = @server.addr[1]
      @thread = Thread.new { loop { accept(@server.accept) } }
    end

    def url
      "http://127.0.0.1:#{@port}"
    end

    def connections
      @lock.synchronize { @connections }
    end

    def request_lines
      Array.new(@lines.size) { @lines.pop }
    end

    def stop
      @thread.kill
      @server.close
      @sockets.pop.close until @sockets.empty?
    end

    private
      def accept(socket)
        @lock.synchronize { @connections += 1 }
        @sockets << socket
        Thread.new do
          line = socket.gets.to_s
          while (header = socket.gets) && header != "\r\n"; end
          @lines << line.strip
          @reply.call(socket)
        rescue IOError, SystemCallError
          nil
        end
      end
  end

  def setup
    WebMock.disable!
    @servers = []
  end

  def teardown
    @servers.each(&:stop)
    WebMock.enable!
  end

  def serve(&reply)
    Server.new(&reply).tap { |server| @servers << server }
  end

  # Hop 1: a real API origin answering the download with a 302 to the storage
  # server's signed URL.
  def account_redirecting_to(storage)
    location = "#{storage.url}#{SIGNED_PATH}"
    api = serve do |socket|
      socket.write("HTTP/1.1 302 Found\r\nLocation: #{location}\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
      socket.close
    end
    config = Basecamp::Config.new(base_url: api.url, timeout: BOUND, max_retries: 1)
    Basecamp::Client.new(config: config, token_provider: token_provider).for_account(account_id)
  end

  def download(account)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    outcome = begin
      account.download_url("https://3.basecampapi.com/#{account_id}/blobs/abc/download/file.bin")
    rescue StandardError => e
      e
    end
    [ outcome, Process.clock_gettime(Process::CLOCK_MONOTONIC) - started ]
  end

  def test_a_storage_host_that_never_answers_fails_within_the_bound
    storage = serve { |_socket| } # reads the request, then holds the socket silent
    error, elapsed = download(account_redirecting_to(storage))

    assert_instance_of Basecamp::NetworkError, error
    assert_operator elapsed, :>=, BOUND * 0.8, "it failed before the bound could have fired"
    assert_operator elapsed, :<, BOUND * 10, "hop 2 waited far past its bound"
    assert_equal [ "GET #{SIGNED_PATH} HTTP/1.1" ], storage.request_lines,
      "the storage host got the signed request, verbatim, and then went silent"
    assert_equal 1, storage.connections, "hop 2 is never retried"
    [ error.message, error.hint.to_s, error.inspect ].each { |text| assert_not_includes text, "SECRET" }
    assert_nil error.cause
  end

  def test_a_slow_but_progressing_body_is_not_cut_off
    chunks = Array.new(15) { |i| format("chunk-%02d;", i) }
    body = chunks.join
    storage = serve do |socket|
      socket.write("HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\n" \
        "Content-Length: #{body.bytesize}\r\nConnection: close\r\n\r\n")
      chunks.each do |chunk|
        sleep BOUND / 5
        socket.write(chunk)
        socket.flush
      end
      socket.close
    end
    result, elapsed = download(account_redirecting_to(storage))

    assert_kind_of Basecamp::DownloadResult, result, -> { "download failed: #{result.inspect}" }
    assert_equal body, result.body
    assert_operator elapsed, :>, BOUND * 2, "the body should have taken longer than the bound in total"
    assert_equal 1, storage.connections
  end
end
