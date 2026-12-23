# frozen_string_literal: true

require "digest"
require "socket"
require "uri"
require "stringio"
require "timeout"

module Basecamp
  # The executor conformance suite (SPEC §13 "Request Executor", "Executor
  # conformance"): what an app runs against its own executor to check it keeps
  # the seam's contract. No test framework and nothing from this repository:
  # it starts a loopback HTTP server on 127.0.0.1, runs each case through the
  # executor (and through a {Client} built on it, for the mapping cases) and
  # returns a {Report}.
  #
  # The executor must send to the URL it is given (an http://127.0.0.1 URL
  # here). The request's headers are the complete set: it sets each one,
  # never appending to a value its own stack adds, and may add headers the
  # request does not carry, Authorization included. Accept and Content-Type
  # must arrive unchanged; User-Agent may be replaced by the app's own,
  # ideally with the SDK's token appended, but must arrive once. Upload
  # progress is checked only for an executor that declares it
  # ({Executor.supports_upload_progress?}).
  #
  # @example In an app's test
  #   report = Basecamp::ExecutorConformance.run(MyExecutor.new)
  #   raise report.to_s unless report.passed?
  module ExecutorConformance
    # The case names, in the order they run.
    CASES = %w[
      sends-as-given statuses-pass-through non-idempotent-once write-redirect-not-followed cache-miss revalidation
      error-keeps-stored redirected-read-whole streaming-body read-your-writes fresh-after-store cancellation late-304
      errors-pass-through
    ].freeze

    # One case's outcome.
    Result = Data.define(:name, :passed, :message) do
      def passed?
        passed
      end

      def to_s
        passed ? "PASS #{name}" : "FAIL #{name}: #{message}"
      end
    end

    # Every case's outcome.
    class Report
      # @return [Array<Result>]
      attr_reader :results

      def initialize(results)
        @results = results.freeze
      end

      # @return [Boolean] whether every case passed
      def passed?
        results.all?(&:passed?)
      end

      # @return [Array<Result>]
      def failures
        results.reject(&:passed?)
      end

      # @param name [String]
      # @return [Result, nil]
      def [](name)
        results.find { |result| result.name == name }
      end

      def to_s
        results.map(&:to_s).join("\n")
      end
    end

    # Raised inside a case to fail it with a message.
    class CaseFailed < StandardError; end

    STREAM_LENGTH = 1024 * 1024
    REVALIDATED_ID = 4242
    # The revalidation case's second resource, which it executes directly.
    PROBED_ID = 4243
    PROBED_BODY = %({"id":#{PROBED_ID},"name":"Probed"})
    # The resource error-keeps-stored reads: 200 with an ETag until the suite
    # turns its failure on.
    STORED_ID = 9
    STORED_ETAG = %("v9")
    STORED_NAME = "Stored"
    STORED_BODY = %({"id": 9, "status": "active", "created_at": "2025-01-01T00:00:00Z", ) +
      %("updated_at": "2025-01-01T00:00:00Z", "name": "Stored", ) +
      %("url": "https://3.basecampapi.com/1/projects/9.json", "app_url": "https://3.basecamp.com/1/projects/9"})
    # read-your-writes' project, read by no other case: a PUT answers 200 with
    # RYW_TOKEN as Fresh-After, a GET 200 with an ETag, Freshness: stale and
    # Cache-Control: private, no-store.
    RYW_ID = 7070
    RYW_TOKEN = "v1.conformance-ryw"
    RYW_BODY = %({"id": 7070, "status": "active", "created_at": "2025-01-01T00:00:00Z", ) +
      %("updated_at": "2025-01-01T00:00:00Z", "name": "Stale", ) +
      %("url": "https://3.basecampapi.com/1/projects/7070.json", "app_url": "https://3.basecamp.com/1/projects/7070"})
    # The 5xx statuses error-keeps-stored answers the stored resource with, in turn.
    FAILING_STATUSES = [ 503, 500 ].freeze
    # The account (and project id) of write-redirect-not-followed's client
    # call, a project update answered 302.
    WRITE_REDIRECT_ACCOUNT = 302
    # Where every write-redirect-not-followed redirect points; it answers
    # anything, so a followed hop succeeds, and is counted there.
    WRITE_REDIRECT_LANDED = "/write-redirect/landed"
    # redirected-read-whole's download hop 1, and the file its redirect leads to.
    DOWNLOAD_PATH = "/download/hop1"
    DOWNLOAD_FILE_PATH = "/download/file"
    # Where hop 1's redirect points: the file's path with a signed-style
    # query, which the file's route requires (404 without it), so a redirect
    # that drops the query is not the one the server sent.
    DOWNLOAD_SIGNED_PATH = "#{DOWNLOAD_FILE_PATH}?sig=conformance".freeze
    # The file: never empty, so an empty body is never the file.
    DOWNLOAD_FILE = "conformance download file".b.freeze
    # How a client read says cache-only and network-only: the Cache-Control
    # a caller sets (this SDK has no cache policy of its own; an executor
    # with a store reads the directive, SPEC §13 "Request Executor" rule 3).
    CACHE_ONLY = RequestOptions.new(headers: { "Cache-Control" => "only-if-cached" })
    NETWORK_ONLY = RequestOptions.new(headers: { "Cache-Control" => "no-cache" })
    # How long the cancellation case waits for the held request to arrive,
    # and for the cancelled call to return.
    ARRIVAL_LIMIT = 5
    # The URL fresh-after-store reads, the ETag of each version of it, the
    # Cache-Control every 200 for it carries (fresh for an hour), the token
    # its reads carry, and the one the server mints on step 4's 200.
    FAS_PATH = "/fresh-after-store/plain.json"
    FAS_ETAGS = { 1 => %("fas-1"), 2 => %("fas-2") }.freeze
    FAS_CACHE_CONTROL = "private, max-age=3600"
    FAS_TOKEN = "v1.conformance-fas"
    FAS_MINTED = "v1.conformance-fas-read"
    # The response headers that describe one exchange, which no store keeps.
    FAS_CLAIMS = %w[Freshness Fresh-After].freeze
    # The URL late-304 reads, and the ETag of each version of it.
    LATE_PATH = "/late-304/plain.json"
    LATE_ETAGS = { 1 => %("late-304-1"), 2 => %("late-304-2") }.freeze

    # The cancellation case's own: like Timeout.timeout's, not a StandardError.
    class Cancelled < Exception # rubocop:disable Lint/InheritException -- a cancellation, not an error
    end

    # The errors-pass-through case's own error: a type no executor or SDK
    # code can know, so only the instance the suite raised can match.
    class PrivateExecutorError < StandardError; end
    private_constant :PrivateExecutorError
    STATUSES = [ 304, 401, 403, 404, 422, 429, 500, 503 ].freeze
    EXPECTED_CODES = {
      304 => ErrorCode::API, 401 => ErrorCode::AUTH, 403 => ErrorCode::FORBIDDEN, 404 => ErrorCode::NOT_FOUND,
      422 => ErrorCode::VALIDATION, 429 => ErrorCode::RATE_LIMIT, 500 => ErrorCode::API, 503 => ErrorCode::API
    }.freeze

    # Seconds a case may take by default. A read-retry policy like Ktor's
    # default (three retries at 1, 2 and 4 s plus up to 1 s jitter each,
    # ~10 s per failing read) spends ~20 s in error-keeps-stored, which reads
    # two 5xx; 60 leaves room for that, and for statuses-pass-through's and
    # non-idempotent-once's client reads answered 500 and 503, which pay the
    # same backoff. An executor whose policy waits longer passes a larger
    # case_timeout, or a conformance run shortens its backoff (keep the rule
    # of what is retried, shorten the wait).
    DEFAULT_CASE_TIMEOUT = 60

    # Runs the suite.
    # @param executor [#call] the executor under test
    # @param cases [Array<String>] a subset of {CASES} to run
    # @param case_timeout [Numeric] seconds a single case may take before it
    #   fails (default {DEFAULT_CASE_TIMEOUT}); an executor's own retries of a
    #   5xx read count against it
    # @return [Report]
    def self.run(executor, cases: CASES, case_timeout: DEFAULT_CASE_TIMEOUT)
      unknown = cases - CASES
      raise UsageError.new("unknown executor conformance cases: #{unknown.join(", ")}") if unknown.any?

      server = LoopbackServer.new
      begin
        Report.new(cases.map { |name| run_case(name, executor, server, case_timeout) })
      ensure
        server.stop
      end
    end

    # @api private
    def self.run_case(name, executor, server, case_timeout)
      Timeout.timeout(case_timeout) { Cases.new(executor, server).public_send(name.tr("-", "_")) }
      Result.new(name: name, passed: true, message: nil)
    rescue CaseFailed => e
      Result.new(name: name, passed: false, message: e.message)
    rescue Timeout::Error
      Result.new(name: name, passed: false, message: "did not finish within #{case_timeout}s")
    rescue StandardError => e
      Result.new(name: name, passed: false, message: "raised #{e.class}: #{e.message}")
    end

    # The cases, one method each. Each raises CaseFailed to fail.
    # @api private
    class Cases
      def initialize(executor, server)
        @executor = executor
        @server = server
      end

      def sends_as_given
        headers = {
          "User-Agent" => Http::USER_AGENT, "Accept" => "application/json", "Content-Type" => "application/json",
          "X-Conformance-Caller" => "caller-value"
        }
        body = '{"hello":"world"}'
        path = "/echo/sends-as-given?a=1&b=two"
        response = @executor.call(request("POST", path, headers: headers,
          body: RequestBody.bytes(body, content_type: "application/json"), idempotent: false))

        seen = @server.requests_for("/echo/sends-as-given")
        check(seen.size == 1, "the server saw #{seen.size} requests, expected 1")
        sent = seen.first
        check(sent[:method] == "POST", "the server saw method #{sent[:method]}, expected POST")
        check(sent[:target] == path, "the server saw #{sent[:target].inspect}, expected #{path.inspect}")
        # The request's headers are the complete set: the executor sets each,
        # never appends to one its own stack also adds. Appending shows up as a
        # second header line or, where the stack folds them, a second value on
        # one line.
        # Accept and Content-Type arrive unchanged. User-Agent may be the
        # app's own (better still with the SDK's token appended), but once.
        %w[Accept Content-Type].each do |name|
          seen_values = values_of(sent, name)
          check(seen_values == [ headers.fetch(name) ],
            "the server saw #{name} as #{seen_values.inspect}, expected exactly once, as " \
            "#{headers.fetch(name).inspect} (set the request's headers; do not append to your stack's own)")
        end
        agents = values_of(sent, "User-Agent")
        check(agents.size == 1 && !agents.first.empty? && !folded?(agents.first),
          "the server saw User-Agent as #{agents.inspect}, expected exactly once (set it, to the request's " \
          "or your app's own with the SDK's token appended; never add a second)")
        headers.except("User-Agent").each do |name, value|
          check(sent[:headers][name.downcase] == value,
            "the server saw #{name}: #{sent[:headers][name.downcase].inspect}, expected #{value.inspect}")
        end
        check(sent[:body] == body, "the server saw body #{sent[:body].inspect}, expected #{body.inspect}")

        check(status_of(response) == 201, "the response status was #{status_of(response).inspect}, expected 201")
        reply = header_of(response, "X-Conformance-Reply")
        check(reply == "reply-value", "the response's X-Conformance-Reply was #{reply.inspect}, expected \"reply-value\"")
        check(response.body.to_s == "echo-body", "the response body was #{response.body.to_s[0, 80].inspect}, expected \"echo-body\"")
      end

      def statuses_pass_through
        STATUSES.each do |status|
          response = @executor.call(request("GET", "/status/#{status}", idempotent: false))
          check(status_of(response) == status, "#{status} came back as status #{status_of(response).inspect}")
          if status == 429
            check(header_of(response, "Retry-After") == "1", "429 came back without its Retry-After")
          end
        end

        client, calls = counted_client
        STATUSES.each do |status|
          calls.clear
          error = capture { client.get("/status/#{status}") }
          check(calls.size == 1, "a client call answered #{status} made #{calls.size} executes, expected 1")
          # A 304 is api_error: the client sent no validator of its own.
          expected = EXPECTED_CODES.fetch(status)
          check(error.is_a?(Basecamp::Error) && error.code == expected,
            "a client call answered #{status} gave #{describe(error)}, expected #{expected}")
          check(error.respond_to?(:http_status) && error.http_status == status,
            "a client call answered #{status} gave an error carrying http_status " \
            "#{error.respond_to?(:http_status) ? error.http_status.inspect : 'none'}, expected #{status}")
          check(error.retry_after == 1, "a client call answered 429 lost its Retry-After") if status == 429
        end
      end

      def non_idempotent_once
        response = @executor.call(request("POST", "/count/non-idempotent", headers: json_headers,
          body: RequestBody.bytes("{}", content_type: "application/json"), idempotent: false))
        check(status_of(response) == 503, "the 503 came back as #{status_of(response).inspect}")
        hits = @server.requests_for("/count/non-idempotent").size
        check(hits == 1, "a non-idempotent request answered 503 reached the server #{hits} times, expected 1")

        client, calls = counted_client
        error = capture { client.get("/count/idempotent") }
        check(calls.size == 1, "a client GET answered 503 made #{calls.size} executes, expected 1")
        check(error.is_a?(Basecamp::Error) && error.code == ErrorCode::API && error.http_status == 503,
          "a client GET answered 503 gave #{describe(error)}, expected api_error 503")
      end

      # An executor may answer a cache-only request from its own store without
      # sending it. One it does send must still say only-if-cached: sent
      # without it, the origin answers the full read, and a miss reported
      # over that answer hides a request the caller said never to make.
      def cache_miss
        outcome = capture do
          @executor.call(request("GET", "/fresh/direct", headers: { "Cache-Control" => "only-if-cached" },
            idempotent: true))
        end
        miss = outcome.is_a?(Executor::CacheMiss) || (!outcome.is_a?(Exception) && status_of(outcome) == 504)
        check(miss, "an only-if-cached GET for a URL never fetched gave #{describe(outcome)}, " \
          "expected Basecamp::Executor::CacheMiss or a 504")
        direct = @server.requests_for("/fresh/direct").size
        check(direct <= 1, "an only-if-cached GET to /fresh/direct reached the server #{direct} times; " \
          "a cache miss is never retried")
        check_only_if_cached("/fresh/direct")

        client, calls = counted_client
        options = RequestOptions.new(headers: { "Cache-Control" => "only-if-cached" })
        error = capture { client.get("/fresh/client", request_options: options) }
        check(calls.size == 1, "a cache-only client call made #{calls.size} executes, expected 1")
        check(error.is_a?(Basecamp::Error) && error.code == ErrorCode::CACHE_MISS && !error.retryable?,
          "a cache-only client call gave #{describe(error)}, expected cache_miss, not retryable")
        hits = @server.requests_for("/fresh/client").size
        check(hits <= 1, "a cache-only client call reached the server #{hits} times; a cache miss is never retried")
        check_only_if_cached("/fresh/client")
      end

      # The server answers the read with 200 and ETag "v1", and the same read
      # carrying If-None-Match: "v1" with a bare 304. The client sent no
      # validator, so both reads must come back as the body: an executor that
      # revalidates resolves the 304 from its own store. Then a second
      # resource, ETag "v2", is executed twice directly: a response marked
      # not_modified must be one the origin answered 304 during that execute
      # (SPEC §13 "Revalidated responses"). The flag is never required.
      def revalidation
        client, calls = counted_client
        reads = Array.new(2) { capture { client.projects.get(project_id: REVALIDATED_ID) } }
        reads.each_with_index do |read, index|
          check(read.is_a?(Hash) && read["name"] == "Revalidated",
            "read #{index + 1} of a revalidated resource gave #{describe(read)}, expected its body " \
            "(an executor that sends If-None-Match must answer the 304 with its stored 200; a raw 304 is api_error)")
        end
        check(calls.size == 2, "two client reads made #{calls.size} executes, expected 2")
        sent = calls.map { |request| request.header("If-None-Match") }.compact
        check(sent.empty?, "the SDK sent If-None-Match #{sent.inspect}; it sends no validator of its own")
        2.times { |index| probe_revalidation(index + 1) }
      end

      # A write answered by a same-origin redirect, direct (a PUT answered
      # 302, a POST answered 307) and through a client (a project update
      # answered 302). The executor returns the 3xx and sends nothing to its
      # Location (SPEC §13 "Request Executor" rule 4, "Redirect Handling"): a
      # followed write is a different write (bc3 302s a recurring entry's PUT
      # to its occurrence) or a bodiless GET whose 200 reads as the write's
      # success. Any request at the Location counts, whatever its method.
      def write_redirect_not_followed
        failures = []
        [ [ "PUT", "/write-redirect/put", 302 ], [ "POST", "/write-redirect/post", 307 ] ].each do |method, path, status|
          before = @server.requests_for(WRITE_REDIRECT_LANDED).size
          operation = OperationInfo.new(service: "ExecutorConformance", operation: "Redirected#{method}",
            is_mutation: true)
          outcome = capture do
            @executor.call(request(method, path, headers: json_headers, operation: operation,
              body: RequestBody.bytes('{"name":"redirected"}', content_type: "application/json"),
              idempotent: method == "PUT"))
          end
          if outcome.is_a?(Basecamp::Error) && outcome.code == ErrorCode::API && outcome.http_status == status
            # A wrapped default executor's verdict on the 3xx: the SDK's own
            # api_error carrying it, which a client surfaces as it is.
            nil
          elsif outcome.is_a?(Exception)
            failures << "#{method} answered #{status}: executor raised #{outcome.class}: #{outcome.message} " \
              "instead of returning the #{status}"
          elsif status_of(outcome) != status
            failures << "#{method} answered #{status}: executor returned #{status_of(outcome).inspect}, not the #{status}"
          end
          sent = @server.requests_for(path).size
          failures << "#{method} answered #{status} reached the server #{sent} times, not once" if sent != 1
          followed = @server.requests_for(WRITE_REDIRECT_LANDED).size - before
          if followed != 0
            failures << "#{method} answered #{status} was followed: #{followed} request(s) reached its Location; " \
              "a write's redirect is returned, never followed"
          end
        end

        account = WRITE_REDIRECT_ACCOUNT
        path = "/#{account}/projects/#{account}.json"
        client, calls = counted_client(account.to_s)
        before = @server.requests_for(WRITE_REDIRECT_LANDED).size
        outcome = capture { client.projects.update(project_id: account, name: "redirected") }
        if !outcome.is_a?(Exception)
          failures << "client: a project update answered 302 succeeded"
        elsif !(outcome.is_a?(Basecamp::Error) && outcome.code == ErrorCode::API && outcome.http_status == 302)
          failures << "client: a project update answered 302 surfaced as #{describe(outcome)}, not api_error 302"
        end
        failures << "client: #{calls.size} executes for one update, not 1" if calls.size != 1
        sent = @server.requests_for(path).size
        failures << "client: the update reached the server #{sent} times, not once" if sent != 1
        followed = @server.requests_for(WRITE_REDIRECT_LANDED).size - before
        failures << "client: the update's 302 was followed: #{followed} request(s) reached its Location" if followed != 0
        check(failures.empty?, failures.join("; "))
      end

      # A read stored, then the same read answered 503 (then 500), through a
      # client, as an app's offline copy reads: network-only (Cache-Control:
      # no-cache) to fetch, cache-only (only-if-cached) to read what is
      # stored. The 5xx surfaces as api_error and leaves the stored copy alone
      # (SPEC §13 "Request Executor" rule 3): an executor that answered the
      # cache-only read before the 5xx answers it the same after, with the
      # body the server sent byte for byte, not the error and not a miss. One
      # that stores nothing (a cache-only miss after the first read) must
      # still miss after the 5xx, not serve the error it stored.
      def error_keeps_stored
        failures = []
        bodies = []
        projects = stored_body_client(bodies).projects
        first = capture { projects.get(project_id: STORED_ID, request_options: NETWORK_ONLY) }
        check(first.is_a?(Hash), "the first read failed: #{describe(first)}")
        failures << "the first read came back as #{first["name"].inspect}" if first["name"] != STORED_NAME
        kind, what = cached_read(projects, bodies)
        stores = kind == :hit
        failures << "the cache-only read after the first read came back as #{what}" if stores && what != STORED_NAME
        check(kind != :other, (failures + [ "the cache-only read after the first read #{what}, " \
          "not the stored copy or cache_miss" ]).join("; "))
        FAILING_STATUSES.each do |status|
          @server.failing_status = status
          outcome = capture { projects.get(project_id: STORED_ID, request_options: NETWORK_ONLY) }
          if !outcome.is_a?(Exception)
            failures << "#{status}: the read answered #{status} succeeded"
          elsif !(outcome.is_a?(Basecamp::Error) && outcome.code == ErrorCode::API && outcome.http_status == status)
            failures << "#{status}: the read #{surfaced(outcome)}, not api_error #{status}"
          end
          kind, what = cached_read(projects, bodies)
          case kind
          when :hit
            failures << "#{status}: the cache-only read after it came back as #{what}, not the stored copy" \
              unless stores && what == STORED_NAME
          when :miss
            failures << "#{status}: the cache-only read after it missed: the #{status} removed the stored copy, " \
              "which a 5xx leaves alone" if stores
          else
            failures << "#{status}: the cache-only read after it #{what}: the #{status} replaced the stored copy"
          end
        end
        check(failures.empty?, failures.join("; "))
      ensure
        @server.failing_status = nil
      end

      # A download's hop 1 (SPEC §14) as the SDK sends it (a GET carrying
      # only User-Agent, the call's request options empty), answered with a
      # long-lived 302 and no body to a file on the same origin, executed
      # three times, so an executor that stores the first answer serves the
      # later ones from its store. Each answer is the redirect itself (the
      # SDK reads its Location and fetches the file) or the file (the
      # executor followed it). A 2xx with any other body is what the SDK hands
      # the caller as the file: an executor that keeps the redirect's empty
      # body under the download's URL as a 2xx serves an empty file.
      def redirected_read_whole
        failures = []
        hop1 = download_hop1
        (1..3).each do |read|
          label = "read #{read}"
          response = capture { @executor.call(hop1) }
          status = response.is_a?(Exception) ? nil : status_of(response)
          if response.is_a?(Exception)
            failures << "#{label}: execute raised #{response.class}: #{response.message}"
          elsif status.is_a?(Integer) && status.between?(300, 399)
            location = header_of(response, "Location").to_s
            unless status == 302 && resolved_location(hop1.url, location) == "#{@server.base_url}#{DOWNLOAD_SIGNED_PATH}"
              failures << "#{label}: returned #{status} with Location #{location.empty? ? "missing" : location}, " \
                "not the redirect the server sent"
            end
          elsif status.is_a?(Integer) && status.between?(200, 299)
            body = response.body.to_s.b
            if body != DOWNLOAD_FILE
              failures << "#{label}: returned #{status} with #{body.bytesize} bytes that are not the file; " \
                "a redirect's empty body kept as a #{status} is handed to the caller as the file"
            end
          else
            failures << "#{label}: returned #{status.inspect}, not the redirect or the file"
          end
        end
        check(failures.empty?, failures.join("; "))
      end

      def streaming_body
        data = (0..255).map(&:chr).join.b * (STREAM_LENGTH / 256)
        reports = []
        body = RequestBody.stream(length: STREAM_LENGTH, content_type: "application/octet-stream",
          on_progress: ->(sent, total) { reports << [ sent, total ] }) { StringIO.new(data) }
        headers = { "User-Agent" => Http::USER_AGENT, "Accept" => "application/json",
                    "Content-Type" => "application/octet-stream" }
        response = @executor.call(request("POST", "/upload/streaming", headers: headers, body: body, idempotent: false))
        check(status_of(response) == 200, "the upload came back as #{status_of(response).inspect}")

        seen = @server.requests_for("/upload/streaming")
        check(seen.size == 1, "the server saw #{seen.size} uploads, expected 1")
        received = seen.first[:body]
        check(received.bytesize == STREAM_LENGTH, "the server received #{received.bytesize} bytes, expected #{STREAM_LENGTH}")
        check(Digest::SHA256.digest(received) == Digest::SHA256.digest(data), "the bytes arrived changed or out of order")
        # Progress is a declared capability (Executor.supports_upload_progress?):
        # checked only when the executor says it reports.
        if Executor.supports_upload_progress?(@executor)
          check(reports.any?, "the executor declares supports_upload_progress? and never called on_progress")
          check(reports.last.first == STREAM_LENGTH,
            "the last progress report said #{reports.last.first} bytes sent, expected #{STREAM_LENGTH}")
        end
      end

      # SPEC §13 "Read-Your-Writes Tokens" through the seam, on one client: an
      # update answered with Fresh-After, then a read, which must reach the
      # server carrying that token exactly once (so the executor returned the
      # update's header and sent the read's as given). The server answers the
      # read stale, marked private, no-store, and the read returns that body.
      # Then a cache-only read of the project must miss: an executor that
      # stored the stale answer fails; one with no store, or one honouring
      # no-store, passes.
      def read_your_writes
        client, = counted_client
        path = "/1/projects/#{RYW_ID}.json"
        update = capture { client.projects.update(project_id: RYW_ID, name: "Fresh") }
        check(!update.is_a?(Exception), "the update failed: #{describe(update)}")
        read = capture { client.projects.get(project_id: RYW_ID) }
        reads = @server.requests_for(path).select { |sent| sent[:method] == "GET" }
        check(reads.size == 1, "the read reached the server #{reads.size} times, not once")
        sent = values_of(reads.first, "Fresh-After")
        check(sent == [ RYW_TOKEN ], "the read reached the server with Fresh-After #{sent.inspect}, expected " \
          "#{RYW_TOKEN.inspect} exactly once: return the update's Fresh-After as the server sent it, and send the " \
          "read's as given")
        check(read.is_a?(Hash) && read["name"] == "Stale", "the stale read gave #{describe(read)}, not its body")
        cached = capture { client.projects.get(project_id: RYW_ID, request_options: CACHE_ONLY) }
        unless cached.is_a?(Basecamp::Error) && cached.code == ErrorCode::CACHE_MISS
          check(false, "the cache-only read after it #{surfaced(cached)}, not cache_miss: a 2xx answered " \
            "Freshness: stale (and Cache-Control: no-store) is never stored")
        end
      end

      # SPEC §13 "Reads that carry Fresh-After": such a GET goes to the
      # origin, is revalidated and its 2xx stored, and no store keeps
      # Freshness or Fresh-After. Six direct executes on a URL no other case
      # reads: (1) a plain GET stores version 1, fresh for an hour; (2) a
      # networkOnly GET shows whether the executor sends validators; (3) a
      # cacheOnly GET shows whether it has a store; (4) a default-policy GET
      # carrying Fresh-After and no-cache, as the SDK sends it, must reach
      # the server (a store that keys on a policy of its own and answers it
      # from storage fails), with If-None-Match for
      # version 1 from an executor that validates) and come back as its 200
      # for version 2, which carries Freshness: fresh and a token; (5) a
      # cacheOnly GET must answer version 2 from a store, carrying neither
      # claim, and miss without one; (6) a GET carrying Fresh-After and
      # no-cache must reach the server (with If-None-Match for version 2 from
      # an executor that validates), whose bare 304 carries no claim, and
      # come back as version 2 carrying neither.
      def fresh_after_store
        failures = []
        @server.fas_version = 1
        first = capture { @executor.call(request("GET", FAS_PATH, headers: fas_headers)) }
        check(fas_version_of(first) == 1, "step 1: the plain GET gave #{describe(first)}, not version 1")
        sent = fas_sent { @executor.call(request("GET", FAS_PATH, headers: fas_headers("Cache-Control" => "no-cache"))) }
        validates = sent.any? { |req| req[:headers]["if-none-match"] == FAS_ETAGS.fetch(1) }
        stored = cached_version(FAS_PATH)
        check(stored.first != :other, "step 3: the cache-only read #{stored[1]}")
        has_store = stored.first == :hit
        check(!has_store || stored[1] == 1, "step 3: the cache-only read #{describe_late(stored)}, not version 1")

        @server.fas_version = 2
        @server.fas_claims = true
        fourth = nil
        sent = fas_sent do
          fourth = capture do
            @executor.call(request("GET", FAS_PATH,
              headers: fas_headers("Fresh-After" => FAS_TOKEN, "Cache-Control" => "no-cache")))
          end
        end
        @server.fas_claims = false
        fas_reached(4, sent, validates ? FAS_ETAGS.fetch(1) : nil, failures,
          "a store's copy predates the write; a GET carrying Fresh-After is not answered from storage")
        if !(status_of(fourth) == 200 && fas_version_of(fourth) == 2)
          failures << "step 4: the GET carrying Fresh-After gave #{describe_versioned(fourth)}, not the server's 200 " \
            "with version 2"
        elsif fas_claims(fourth) != "Freshness: fresh and Fresh-After: #{FAS_MINTED}"
          failures << "step 4: the server's 200 came back carrying #{fas_claims(fourth).then { |c| c.empty? ? "neither claim" : c }}, " \
            "not Freshness: fresh and Fresh-After: #{FAS_MINTED}: a store keeps neither, but returns the 200 as received"
        end

        fifth = cached_version(FAS_PATH)
        if fifth.first == :other
          failures << "step 5: the cache-only read #{fifth[1]}"
        elsif has_store && fifth[0..1] != [ :hit, 2 ]
          failures << "step 5: the cache-only read #{describe_late(fifth)}, not version 2: a GET carrying Fresh-After " \
            "has its 2xx stored like any other (a store that steps aside for it keeps the body from before the write)"
        end
        failures << "step 5: the cache-only read carried #{fas_claims(fifth[2])}: a store keeps neither response " \
          "header" if fifth.first == :hit && !fas_claims(fifth[2]).empty?

        sixth = nil
        sent = fas_sent do
          sixth = capture do
            @executor.call(request("GET", FAS_PATH,
              headers: fas_headers("Fresh-After" => FAS_TOKEN, "Cache-Control" => "no-cache")))
          end
        end
        fas_reached(6, sent, validates ? FAS_ETAGS.fetch(2) : nil, failures, "a GET carrying no-cache goes to the origin")
        if !(status_of(sixth).is_a?(Integer) && status_of(sixth).between?(200, 299) && fas_version_of(sixth) == 2)
          failures << "step 6: the GET carrying Fresh-After and no-cache gave #{describe_versioned(sixth)}, not " \
            "version 2"
        elsif !fas_claims(sixth).empty?
          failures << "step 6: the answer to a bare 304 carried #{fas_claims(sixth)}: a 304 answered from the store " \
            "carries the 304's own, never the stored response's"
        end
        check(failures.empty?, failures.join("; "))
      ensure
        @server.fas_claims = false
      end

      # Cancels only once the server has the request: a call cancelled before
      # its request is on the wire proves nothing about the executor's
      # transport. The cancellation is Ruby's own, Thread#raise with an
      # exception outside StandardError (as Timeout.timeout's is), and must
      # come back unwrapped. The cancelled request must also end at the server
      # while it still holds the reply: an executor that hands the caller its
      # cancellation but leaves the send running behind it keeps the
      # connection, and whatever the request does, going. Every held exchange
      # that arrived must end, not just one: an executor that sent the request
      # twice and cancelled one send leaves the other running. The replies are
      # released only after that verdict, so such a send can still finish.
      def cancellation
        client, = counted_client
        worker = Thread.new do
          client.get("/hold")
        rescue Exception => e # rubocop:disable Lint/RescueException -- the outcome under test
          e
        end
        begin
          arrived = arrived?("/hold")
          worker.raise(Cancelled) if arrived
          outcome = worker.join(ARRIVAL_LIMIT) ? worker.value : :still_running
          worker.kill if outcome == :still_running
          ended = arrived && within(ARRIVAL_LIMIT) { @server.open_holds("/hold").zero? }
        ensure
          @server.release_held
        end
        check(arrived, "the held request never reached the server within #{ARRIVAL_LIMIT}s, so there was no " \
          "call in flight to cancel (send the request over the network to the URL given)")
        check(outcome.is_a?(Cancelled),
          "cancelling a call held by the server gave #{describe(outcome)}, expected the cancellation " \
          "(#{Cancelled}, raised into the calling thread) propagated unwrapped")
        check(ended, "cancelling a call held by the server left the request open at the server for " \
          "#{ARRIVAL_LIMIT}s (end every exchange the call sent when the caller's thread is cancelled; do not leave " \
          "one running detached)")
      end

      # A 304 that arrives after a newer response was stored refreshes only
      # the entry its own request validated (SPEC §13 "Page walks", §17 step
      # 2): it never writes the older entry back over the newer one. Read A,
      # network-only (Cache-Control: no-cache) so that a store with a fresh
      # entry still sends it, goes out carrying If-None-Match for version 1,
      # and the server holds it; meanwhile read B, network-only too, stores
      # version 2 under another ETag; then A is answered with a bare 304. A must come back 2xx, and a
      # cache-only read must still answer version 2. An executor that stores
      # nothing, sends no validator, or never lets B past the held A passes.
      # This SDK has no page walks, so the case runs outside any walk alone.
      def late_304
        label = "outside a walk"
        failures = []
        @server.late_version = 1
        # Version 1, stored by a plain read.
        @executor.call(request("GET", LATE_PATH, headers: late_headers))
        stored = late_read
        check(stored.first != :other, "#{label}: the cache-only read after the first read #{stored.last}")
        late_revalidated(label, failures) if stored.first == :hit
        check(failures.empty?, failures.join("; "))
      ensure
        @server.hold_next_late = false
        @server.release_late
      end

      # The rest of late-304, for an executor that stored version 1: A held,
      # B stored, A released. A is ended, released or not, before it returns.
      def late_revalidated(label, failures)
        @server.hold_next_late = true
        a = Thread.new { capture { @executor.call(request("GET", LATE_PATH, headers: late_headers(no_cache: true))) } }
        within(ARRIVAL_LIMIT) { @server.late_held? || !a.alive? }
        held = @server.late_held?
        @server.hold_next_late = false
        check(held || !a.alive?, "#{label}: read A neither reached the server nor came back within #{ARRIVAL_LIMIT}s")
        # Unheld, A came back first: it sent no If-None-Match for version 1,
        # so nothing comes back late.
        late_overtaken(label, failures, a) if held
      ensure
        @server.release_late
        a&.kill unless a&.join(ARRIVAL_LIMIT)
      end

      # B stores version 2 while A is held, then A's 304 is released. B is
      # ended, released or not, before it returns.
      def late_overtaken(label, failures, a)
        @server.late_version = 2
        b = Thread.new { capture { @executor.call(request("GET", LATE_PATH, headers: late_headers(no_cache: true))) } }
        # B waits on A (one connection, or coalesced reads): no newer entry
        # can land first. Or B's 200 was not stored: nothing newer for A's
        # 304 to overwrite. Either way it passes.
        newer = b.join(ARRIVAL_LIMIT) ? late_read : nil
        # A that already ended (its own timeout, say, while B waited behind
        # it) gets no reply at all, so nothing can come back late: it passes.
        pending = a.alive?
        @server.release_late
        answered = a.join(ARRIVAL_LIMIT) ? a.value : :still_running
        if pending && newer == [ :hit, 2 ]
          status = answered.is_a?(Exception) || answered == :still_running ? nil : status_of(answered)
          unless status.is_a?(Integer) && status.between?(200, 299)
            failures << "#{label}: read A, answered 304 after a newer 200 was stored, came back " \
              "#{status ? "with #{status}" : "as #{answered == :still_running ? "nothing" : describe(answered)}"}"
          end
          after = late_read
          failures << "#{label}: after a 304 for version 1 arrived late, the cache-only read " \
            "#{describe_late(after)}, not version 2" if after != [ :hit, 2 ]
        end
      ensure
        @server.release_late
        b&.kill unless b&.join(ARRIVAL_LIMIT)
      end

      # The SDK side of the seam (SPEC §13 "The executor's own errors are the
      # app's"): a client on an executor that raises an error of the suite's
      # own type surfaces that same instance, not wrapped, copied or
      # re-rendered. The suite supplies the raising executor, so the app's
      # executor is not called; this checks the SDK version the app links.
      def errors_pass_through
        thrown = PrivateExecutorError.new("the suite's own executor error")
        raising = ->(_request) { raise thrown }
        client = Client.new(config: Config.new(base_url: @server.base_url), executor: raising).for_account("1")
        outcome = capture { client.projects.get(project_id: 1) }
        check(outcome.equal?(thrown),
          "a client call whose executor raised #{thrown.class} gave #{describe(outcome)}, expected that same " \
          "instance, unwrapped")
      end

      private

      # One direct execute of the second resource. Unmarked, anything goes;
      # marked not_modified, the server must have had a request during it,
      # the last carrying the resource's ETag as If-None-Match (so it was
      # answered 304), and the response must be the stored 200.
      def probe_revalidation(number)
        path = "/1/projects/#{PROBED_ID}.json"
        before = @server.requests_for(path).size
        response = @executor.call(request("GET", path,
          headers: { "User-Agent" => Http::USER_AGENT, "Accept" => "application/json" }))
        if ExecutorResponse.not_modified?(response)
          seen = @server.requests_for(path).drop(before)
          check(seen.any?, "probe #{number} came back not_modified, but no request reached the server during it " \
            "(mark only a response the origin answered 304, never one the cache served by itself)")
          validator = seen.last[:headers]["if-none-match"]
          check(validator == %("v2"), "probe #{number} came back not_modified, but its last request carried " \
            "If-None-Match #{validator.inspect}, not the resource's ETag \"v2\", so the server answered it 200 " \
            "(mark only a response the origin answered 304)")
          check(status_of(response) == 200 && response.body.to_s == PROBED_BODY,
            "probe #{number} came back not_modified as #{describe(response)} with body " \
            "#{response.body.to_s[0, 80].inspect}, expected the stored 200 with #{PROBED_BODY.inspect}")
        end
      end

      # A late-304 read's headers, as the SDK's reads carry them; no-cache
      # for a network-only read.
      def late_headers(no_cache: false, only_if_cached: false)
        headers = { "User-Agent" => Http::USER_AGENT, "Accept" => "application/json" }
        headers["Cache-Control"] = "no-cache" if no_cache
        headers["Cache-Control"] = "only-if-cached" if only_if_cached
        headers
      end

      # A cache-only read of late-304's resource: [:hit, version] (nil when
      # the body names none), [:miss] on CacheMiss or a 504, or [:other, what
      # came back].
      def late_read
        cached_version(LATE_PATH).first(2)
      end

      # A cache-only read of a versioned resource ({"fetched":N}):
      # [:hit, version, response] (version nil when the body names none),
      # [:miss] on CacheMiss or a 504, or [:other, what came back].
      def cached_version(path)
        response = @executor.call(request("GET", path, headers: late_headers(only_if_cached: true)))
        status = status_of(response)
        if status == 504
          [ :miss ]
        elsif status.is_a?(Integer) && status.between?(200, 299)
          [ :hit, fas_version_of(response), response ]
        else
          [ :other, "came back as #{describe(response)}" ]
        end
      rescue Executor::CacheMiss
        [ :miss ]
      rescue StandardError => e
        [ :other, "raised #{e.class}: #{e.message}" ]
      end

      # The version a {"fetched":N} body names, or nil.
      def fas_version_of(response)
        fetched = response.respond_to?(:body) ? JSON.parse(response.body.to_s) : nil
        fetched.is_a?(Hash) ? fetched["fetched"] : nil
      rescue JSON::ParserError
        nil
      end

      # describe, naming the version a response's body carries.
      def describe_versioned(outcome)
        version = status_of(outcome) ? fas_version_of(outcome) : nil
        version ? "#{describe(outcome)} with version #{version}" : describe(outcome)
      end

      # A fresh-after-store read's headers, as the SDK's reads carry them.
      def fas_headers(extra = {})
        { "User-Agent" => Http::USER_AGENT, "Accept" => "application/json" }.merge(extra)
      end

      # The requests for fresh-after-store's URL that reached the server
      # while the block ran, cache-only ones aside.
      def fas_sent
        before = @server.requests_for(FAS_PATH).size
        yield
        @server.requests_for(FAS_PATH).drop(before).reject do |sent|
          Http.only_if_cached?(sent[:headers]["cache-control"])
        end
      end

      # Notes in failures a step's GET that never reached the server, or
      # reached it without If-None-Match: validator when one is expected.
      def fas_reached(step, sent, validator, failures, reason)
        if sent.empty?
          failures << "step #{step}: the GET carrying Fresh-After never reached the server (#{reason})"
        elsif validator && sent.last[:headers]["if-none-match"] != validator
          failures << "step #{step}: the GET carrying Fresh-After reached the server with If-None-Match " \
            "#{sent.last[:headers]["if-none-match"].inspect}, not #{validator}: a store sends the validators it " \
            "would for that URL, rather than stepping aside"
        end
      end

      # "Freshness: fresh and Fresh-After: …" for the claims a response
      # carries, or "" when it carries neither.
      def fas_claims(response)
        FAS_CLAIMS.filter_map { |name| (value = header_of(response, name)) && "#{name}: #{value}" }.join(" and ")
      end

      def describe_late(read)
        case read.first
        when :hit then "answered version #{read[1] || "unknown"}"
        when :miss then "missed"
        else read[1]
        end
      end

      def request(method, path, headers: {}, body: nil, idempotent: true, operation: nil, operation_id: nil)
        ExecutorRequest.new(method: method, url: "#{@server.base_url}#{path}", headers: headers.freeze, body: body,
          idempotent: idempotent, request_options: RequestOptions::EMPTY, operation: operation,
          operation_id: operation_id)
      end

      # A cache-only read of error-keeps-stored's resource through projects:
      # [:hit, name] when the executor returned the stored body byte for byte
      # (bodies records what it returned), [:hit, what differed] otherwise,
      # [:miss] on cache_miss, or [:other, what came back].
      def cached_read(projects, bodies)
        bodies.clear
        project = projects.get(project_id: STORED_ID, request_options: CACHE_ONLY)
        name = project.is_a?(Hash) ? project["name"].to_s : project.class.to_s
        body = bodies.last.to_s
        [ :hit, body == STORED_BODY.b ? name : "#{name} with body #{body[0, 80].inspect} (#{body.bytesize} bytes), " \
          "not the #{STORED_BODY.bytesize} bytes the server sent" ]
      rescue Basecamp::Error => e
        e.code == ErrorCode::CACHE_MISS ? [ :miss ] : [ :other, surfaced(e) ]
      rescue StandardError => e
        [ :other, "raised #{e.class}: #{e.message}" ]
      end

      # A download's hop 1 exactly as this SDK hands it to an executor: the
      # request AccountClient#download_url builds (operation, operation id,
      # headers, idempotent, the DownloadURL retry policy under a default
      # Config's cap and delay), captured from a client on the suite's server
      # whose executor records it and answers it without sending anything.
      def download_hop1
        captured = nil
        recorder = lambda do |request|
          captured = request
          ExecutorResponse.new(status: 200, headers: { "Content-Type" => "application/octet-stream" }, body: DOWNLOAD_FILE)
        end
        Client.new(config: Config.new(base_url: @server.base_url), executor: recorder).for_account("1")
          .download_url("#{@server.base_url}#{DOWNLOAD_PATH}")
        captured or raise CaseFailed, "the SDK's download path handed the executor no hop-1 request"
      end

      # A Location resolved against the URL it answered, as the complete
      # absolute URL string (scheme, userinfo, host, port, escaped path,
      # query), or nil when it is missing or does not parse.
      def resolved_location(url, location)
        location.empty? ? nil : URI.join(url, location).to_s
      rescue URI::Error
        nil
      end

      # "surfaced api_error (HTTP 503)", or what else an outcome was.
      def surfaced(outcome)
        if outcome.is_a?(Basecamp::Error)
          "surfaced #{outcome.code} (HTTP #{outcome.http_status || "none"})"
        else
          "gave #{describe(outcome)}"
        end
      end

      def json_headers
        { "User-Agent" => Http::USER_AGENT, "Accept" => "application/json", "Content-Type" => "application/json" }
      end

      # A client on the executor, bound to account (1 unless given), and the
      # list of the requests it hands the executor.
      def counted_client(account = "1")
        calls = []
        executor = @executor
        counting = lambda do |request|
          calls << request
          executor.call(request)
        end
        config = Config.new(base_url: @server.base_url)
        [ Client.new(config: config, executor: counting).for_account(account), calls ]
      end

      # A client on the executor whose replies for error-keeps-stored's
      # resource land in bodies, as the bytes the executor returned.
      def stored_body_client(bodies)
        executor = @executor
        recording = lambda do |request|
          executor.call(request).tap do |response|
            bodies << response.body.to_s.b \
              if response.respond_to?(:body) && URI(request.url).path.match?(%r{/projects/#{STORED_ID}(\.json)?\z})
          end
        end
        Client.new(config: Config.new(base_url: @server.base_url), executor: recording).for_account("1")
      end

      # Whether a request for suffix reached the server within ARRIVAL_LIMIT.
      def arrived?(suffix)
        within(ARRIVAL_LIMIT) { @server.requests_for(suffix).any? }
      end

      # Whether the block turns true within limit seconds, polled.
      def within(limit)
        deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + limit
        sleep 0.01 until yield || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
        yield
      end

      # Fails when a request to path reached the server without the
      # only-if-cached directive, on any of its Cache-Control lines.
      def check_only_if_cached(path)
        bare = @server.requests_for(path).reject do |sent|
          Http.only_if_cached?(values_of(sent, "Cache-Control").join(","))
        end
        check(bare.empty?, "a cache-only request to #{path} reached the server without only-if-cached " \
          "(answer it from your store, or send it with the request's Cache-Control as given)")
      end

      def values_of(sent, name)
        sent[:header_lines].select { |key, _| key == name.downcase }.map(&:last)
      end

      # Two values folded onto one line, "a, b": a comma outside a
      # parenthesised comment, which a single product list never has.
      def folded?(value)
        value.gsub(/\([^)]*\)/, "").include?(",")
      end

      def capture
        yield
      rescue StandardError => e
        e
      end

      def status_of(response)
        response.respond_to?(:status) ? response.status : nil
      end

      def header_of(response, name)
        headers = response.respond_to?(:headers) ? response.headers : nil
        headers&.find { |key, _| key.to_s.casecmp?(name) }&.last
      end

      def describe(value)
        case value
        when Basecamp::Error then "#{value.class} (#{value.code}, http_status #{value.http_status.inspect})"
        when Exception then "#{value.class}: #{value.message}"
        when nil then "nil"
        else
          status_of(value) ? "a #{status_of(value)} response" : value.class.to_s
        end
      end

      def check(condition, message)
        raise CaseFailed, message unless condition
      end
    end

    # A minimal HTTP/1.1 server on 127.0.0.1 (WEBrick is no longer in the
    # standard library). One request per connection; every response closes.
    #
    # Routes, by path:
    # - any request carrying Cache-Control: only-if-cached is answered 504,
    #   standing in for a shared cache in front of the origin that holds
    #   nothing for it (RFC 9111 §5.2.1.7);
    # - /echo/... answers 201 with X-Conformance-Reply and "echo-body";
    # - .../projects/7070(.json) answers a GET 200 with ETag "vryw",
    #   Freshness: stale and Cache-Control: private, no-store, and anything
    #   else 200 with Fresh-After: v1.conformance-ryw;
    # - .../projects/4242(.json) answers 200 with ETag "v1", or a bare 304 when
    #   the request carries If-None-Match: "v1"; .../projects/4243(.json)
    #   likewise with ETag "v2";
    # - .../status/NNN answers NNN (429 with Retry-After: 1);
    # - .../projects/9(.json) answers 200 with ETag "v9" and
    #   Cache-Control: max-age=3600, or a bare 304 to
    #   If-None-Match: "v9", until {#failing_status=} sets a status, which then
    #   answers every request for it that gets this far;
    # - /write-redirect/put and /302/projects/302.json answer 302, and
    #   /write-redirect/post 307, each to /write-redirect/landed, which
    #   answers anything 200;
    # - /download/hop1 answers a long-lived 302 with no body to
    #   /download/file?sig=conformance, which answers 200 with the file (and
    #   /download/file without that query 404);
    # - .../count/... answers 503;
    # - /upload/... answers 200 once the whole body has arrived;
    # - .../hold answers 200 only when released (or after 10 seconds), and
    #   records each held request closed if the client ends it while held;
    # - /fresh-after-store/plain.json answers 200 with {"fetched":N}, ETag
    #   "fas-N" and Cache-Control: private, max-age=3600 for its current
    #   version N ({#fas_version=}), or a bare 304 to If-None-Match for that
    #   version; while {#fas_claims=} is on, its 200 also carries
    #   Freshness: fresh and Fresh-After: v1.conformance-fas-read;
    # - /late-304/plain.json answers 200 with {"fetched":N} and ETag
    #   "late-304-N" for its current version N ({#late_version=}), or a bare
    #   304 to If-None-Match for that version; once {#hold_next_late=} arms
    #   it, the next request carrying If-None-Match: "late-304-1" is held
    #   until {#release_late} (or after 10 seconds) and answered with a bare
    #   304 for version 1, whatever the version by then. Each connection is
    #   served on its own thread, so other requests are answered meanwhile;
    # - anything else answers 200 with "[]".
    # @api private
    class LoopbackServer
      HOLD_LIMIT = 10

      def initialize
        @server = TCPServer.new("127.0.0.1", 0)
        @requests = []
        @mutex = Mutex.new
        @released = false
        @failing = nil
        @closed = []
        @late_version = 1
        @fas_version = 1
        @fas_claims = false
        @hold_next_late = false
        @late_release = nil
        @threads = []
        @acceptor = Thread.new { accept_loop }
      end

      def base_url
        "http://127.0.0.1:#{@server.addr[1]}"
      end

      # The requests whose path ends with suffix.
      def requests_for(suffix)
        @mutex.synchronize { @requests.select { |r| r[:target].split("?", 2).first.end_with?(suffix) } }
      end

      # How many held requests whose path ends with suffix arrived, less those
      # the client ended while the server still held their reply.
      def open_holds(suffix)
        @mutex.synchronize do
          @requests.count { |r| held?(r) && r[:target].split("?", 2).first.end_with?(suffix) } -
            @closed.count { |path| path.end_with?(suffix) }
        end
      end

      # The status every request for error-keeps-stored's resource is
      # answered with, or nil while it answers 200.
      def failing_status
        @mutex.synchronize { @failing }
      end

      def failing_status=(status)
        @mutex.synchronize { @failing = status }
      end

      # Releases every held reply, now and from here on.
      def release_held
        @mutex.synchronize { @released = true }
      end

      # late-304's resource's current version.
      def late_version=(version)
        @mutex.synchronize { @late_version = version }
      end

      # fresh-after-store's resource's current version.
      def fas_version=(version)
        @mutex.synchronize { @fas_version = version }
      end

      # Whether fresh-after-store's 200 carries Freshness and Fresh-After.
      def fas_claims=(on)
        @mutex.synchronize { @fas_claims = on }
      end

      # Whether the next request carrying If-None-Match for late-304's
      # version 1 is held.
      def hold_next_late=(armed)
        @mutex.synchronize { @hold_next_late = armed }
      end

      # Whether a late-304 reply is held now.
      def late_held?
        @mutex.synchronize { !@late_release.nil? }
      end

      # Answers the held late-304 reply, if one is held.
      def release_late
        @mutex.synchronize { @late_release.tap { @late_release = nil } }&.push(true)
      end

      def stop
        @server.close
        @acceptor.join(1)
        @threads.each { |thread| thread.join(1) }
      rescue IOError
        nil
      end

      private

      def accept_loop
        loop do
          socket = @server.accept
          @threads << Thread.new(socket) { |s| serve(s) }
        end
      rescue IOError, Errno::EBADF
        nil
      end

      def serve(socket)
        request = read_request(socket)
        if request
          @mutex.synchronize { @requests << request }
          hold(socket, request[:target].split("?", 2).first) if held?(request)
          release = late_hold(request)
          write_response(socket, *(release ? held_late(release) : answer(request)))
        end
      rescue IOError, SystemCallError
        nil
      ensure
        socket.close unless socket.closed?
      end

      def read_request(socket)
        line = socket.gets("\r\n")
        line && read_request_after(socket, line)
      end

      def read_request_after(socket, line)
        method, target, = line.split(" ", 3)
        headers = {}
        lines = []
        while (header = socket.gets("\r\n")) && header != "\r\n"
          name, value = header.chomp("\r\n").split(":", 2)
          name = name.strip.downcase
          lines << [ name, value.to_s.strip ]
          # Repeated lines combine with commas (RFC 9110 §5.3), so a directive
          # on any Cache-Control line counts.
          headers[name] = [ headers[name], value.to_s.strip ].compact.join(", ")
        end
        socket.write("HTTP/1.1 100 Continue\r\n\r\n") if headers["expect"]&.casecmp?("100-continue")
        { method: method, target: target, headers: headers, header_lines: lines, body: read_body(socket, headers) }
      end

      def read_body(socket, headers)
        if headers["transfer-encoding"]&.downcase&.include?("chunked")
          body = "".b
          loop do
            size = socket.gets("\r\n").to_s.split(";").first.to_i(16)
            if size.zero?
              socket.gets("\r\n")
              break
            end
            body << socket.read(size)
            socket.read(2)
          end
          body
        elsif headers["content-length"]
          socket.read(headers["content-length"].to_i).to_s.b
        else
          "".b
        end
      end

      # Whether the request is one the server holds its reply back for: the
      # hold watches the socket, so it runs here rather than in answer, which
      # a subclass may override.
      def held?(request)
        request[:target].split("?", 2).first.end_with?("/hold") &&
          !Http.only_if_cached?(request[:headers]["cache-control"])
      end

      # The queue the late-304 reply waits on, when this request is the one
      # armed to be held (which disarms it), or nil.
      def late_hold(request)
        @mutex.synchronize do
          if @hold_next_late && request[:target].split("?", 2).first == LATE_PATH &&
              !Http.only_if_cached?(request[:headers]["cache-control"]) &&
              request[:headers]["if-none-match"] == LATE_ETAGS.fetch(1)
            @hold_next_late = false
            @late_release = Queue.new
          end
        end
      end

      # Waits for {#release_late} (or HOLD_LIMIT), then a bare 304 for version 1.
      def held_late(release)
        release.pop(timeout: HOLD_LIMIT)
        [ 304, { "ETag" => LATE_ETAGS.fetch(1) }, "" ]
      end

      def answer(request)
        path = request[:target].split("?", 2).first
        if Http.only_if_cached?(request[:headers]["cache-control"])
          [ 504, {}, "" ]
        elsif path == "/write-redirect/put" || path == "/#{WRITE_REDIRECT_ACCOUNT}/projects/#{WRITE_REDIRECT_ACCOUNT}.json"
          [ 302, { "Location" => WRITE_REDIRECT_LANDED, "X-Request-Id" => "req-302" }, "" ]
        elsif path == "/write-redirect/post"
          [ 307, { "Location" => WRITE_REDIRECT_LANDED, "X-Request-Id" => "req-307" }, "" ]
        elsif path == WRITE_REDIRECT_LANDED
          [ 200, { "Content-Type" => "application/json" }, STORED_BODY ]
        elsif path == DOWNLOAD_PATH
          [ 302, { "Location" => DOWNLOAD_SIGNED_PATH, "Cache-Control" => "max-age=31536000" }, "" ]
        elsif path == DOWNLOAD_FILE_PATH && request[:target] != DOWNLOAD_SIGNED_PATH
          [ 404, { "Content-Type" => "application/json" }, '{"error":"unsigned"}' ]
        elsif path == DOWNLOAD_FILE_PATH
          [ 200, { "Content-Type" => "application/octet-stream", "Cache-Control" => "max-age=31536000",
                   "ETag" => %("vfile") }, DOWNLOAD_FILE ]
        elsif path.match?(%r{/projects/#{STORED_ID}(\.json)?\z})
          status = failing_status
          status ? status_response(status) : revalidated(request[:headers]["if-none-match"], STORED_ETAG, STORED_BODY,
            "Cache-Control" => "max-age=3600")
        elsif path.match?(%r{/projects/#{RYW_ID}(\.json)?\z})
          if request[:method] == "GET"
            [ 200, { "Content-Type" => "application/json", "ETag" => %("vryw"), "Freshness" => "stale",
                     "Cache-Control" => "private, no-store" }, RYW_BODY ]
          else
            [ 200, { "Content-Type" => "application/json", "Fresh-After" => RYW_TOKEN }, RYW_BODY ]
          end
        elsif path.start_with?("/echo/")
          [ 201, { "X-Conformance-Reply" => "reply-value", "Content-Type" => "text/plain" }, "echo-body" ]
        elsif path.match?(%r{/projects/#{REVALIDATED_ID}(\.json)?\z})
          revalidated(request[:headers]["if-none-match"], %("v1"), %({"id":#{REVALIDATED_ID},"name":"Revalidated"}))
        elsif path.match?(%r{/projects/#{PROBED_ID}(\.json)?\z})
          revalidated(request[:headers]["if-none-match"], %("v2"), PROBED_BODY)
        elsif (status = path[%r{/status/(\d{3})\z}, 1])
          status_response(status.to_i)
        elsif path.include?("/count/")
          [ 503, { "Content-Type" => "application/json" }, '{"error":"unavailable"}' ]
        elsif path.start_with?("/upload/")
          [ 200, { "Content-Type" => "application/json" }, %({"size":#{request[:body].bytesize}}) ]
        elsif path.end_with?("/hold")
          [ 200, { "Content-Type" => "application/json" }, "{}" ]
        elsif path == FAS_PATH
          version, claims = @mutex.synchronize { [ @fas_version, @fas_claims ] }
          extra = { "Cache-Control" => FAS_CACHE_CONTROL }
          extra.update("Freshness" => "fresh", "Fresh-After" => FAS_MINTED) if claims
          revalidated(request[:headers]["if-none-match"], FAS_ETAGS.fetch(version), %({"fetched":#{version}}), extra)
        elsif path == LATE_PATH
          version = @mutex.synchronize { @late_version }
          revalidated(request[:headers]["if-none-match"], LATE_ETAGS.fetch(version), %({"fetched":#{version}}))
        else
          [ 200, { "Content-Type" => "application/json" }, "[]" ]
        end
      end

      # Holds the reply until released or HOLD_LIMIT, watching the socket: the
      # client ending the exchange shows as end of stream (or a reset) on a
      # connection that sends nothing more after its request.
      def hold(socket, path)
        deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + HOLD_LIMIT
        until Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline
          break if @mutex.synchronize { @released }

          if peer_closed?(socket)
            @mutex.synchronize { @closed << path }
            break
          end
          sleep 0.02
        end
      end

      def peer_closed?(socket)
        socket.read_nonblock(1, exception: false).nil?
      rescue Errno::ECONNRESET
        true
      end

      def revalidated(validator, etag, body, extra = {})
        if validator == etag
          [ 304, { "ETag" => etag }, "" ]
        else
          [ 200, { "Content-Type" => "application/json", "ETag" => etag }.merge(extra), body ]
        end
      end

      def status_response(status)
        headers = { "Content-Type" => "application/json" }
        headers["Retry-After"] = "1" if status == 429
        body = status == 304 ? "" : %({"error":"status #{status}"})
        headers.delete("Content-Type") if status == 304
        [ status, headers, body ]
      end

      def write_response(socket, status, headers, body)
        head = +"HTTP/1.1 #{status} Status\r\n"
        headers.each { |name, value| head << "#{name}: #{value}\r\n" }
        head << "Content-Length: #{body.bytesize}\r\n" unless status == 304
        head << "Connection: close\r\n\r\n"
        socket.write(head)
        socket.write(body) unless status == 304
      end
    end
  end
end
