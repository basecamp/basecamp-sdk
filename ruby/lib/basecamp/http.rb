# frozen_string_literal: true

require "faraday"
require "json"
require "securerandom"
require "set"
require "time"
require "timeout"
require "uri"

module Basecamp
  # HTTP client layer with retry, backoff, and caching support.
  # This is an internal class used by Client; you typically don't use it directly.
  class Http
    # Default User-Agent header
    USER_AGENT = "basecamp-sdk-ruby/#{VERSION} (api:#{API_VERSION})".freeze

    # One request's on_request_start and on_request_end, paired: the end fires
    # at most once, and only for a request whose start fired. A send path
    # reports its own outcomes through #on_request_end; #abandon ends one an
    # exception cut short that no rescue reported (a cancellation:
    # Timeout.timeout, Thread#raise of a non-StandardError; or anything else).
    # @api private
    class RequestPair
      def initialize(hooks)
        @hooks = hooks
        @info = nil
        @ended = false
      end

      def start(info)
        @hooks.on_request_start(info)
        @info = info
        @started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      def on_request_end(info, result)
        unless @ended
          @ended = true
          @hooks.on_request_end(info, result)
        end
      end

      def abandon(error)
        if @info
          duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - @started_at
          on_request_end(@info, RequestResult.new(duration: duration, error: error))
        end
      end
    end

    # Faraday's :json request middleware, except that a body that reads (a
    # RequestBody's stream, an IO) passes through as its bytes: :json would
    # otherwise encode the IO object itself whenever the Content-Type is JSON.
    # @api private
    class JsonUnlessStream < Faraday::Request::Json
      def on_request(env)
        super unless env[:body].respond_to?(:read)
      end
    end

    # Normalizes Person-shaped objects in parsed JSON, finding them the TWO ways
    # the reference finds them (go/pkg/basecamp/normalize.go):
    #
    # 1. by TYPE TAG — any object carrying "personable_type" (+normalizePersonIds+,
    #    normalize.go:16);
    # 2. by STRUCTURAL POSITION — the "creator" object and each "participants"
    #    element, at any depth, WHETHER OR NOT they carry "personable_type"
    #    (+normalizeEmbeddedPersonIds+, normalize.go:83).
    #
    # The second one is not a refinement of the first, and this method had only
    # the first. BC3's embedded creator and participants people frequently omit
    # "personable_type" — the reference's own comment (normalize.go:78-82) says
    # that is why the pass exists — so their string ids reached callers
    # unconverted: 62 of the 74 measured rows of GoPersonIds::CORPUS differed
    # from the reference for a bare {"creator":{"id":…}}, and the twelve that
    # agreed did so only because "leave the string" is also what doing nothing
    # looks like. The visible cost was on a write: an update of a schedule entry
    # whose participants came back with string ids raised where the reference
    # read the number and proceeded. (The edit composites now read a person id
    # themselves, through {Ids.person_from_wire}; this pass is still what the
    # reference does here.)
    #
    # Whichever way a person is found, the id rule is the same one
    # ({coerce_person_id}, the reference's shared coercePersonID):
    # - Signed decimal strings: coerced to Integer, no system_label
    # - Non-numeric sentinels (e.g. "basecamp"): id becomes 0, system_label preserves original
    # - Numeric overflow: left as the string, for the reader to refuse
    #
    # ONE WALK, where the reference makes two passes over the same tree. That is
    # sound only because {coerce_person_id} is idempotent — it returns untouched
    # unless the id is a String, and it leaves a String behind only in the
    # overflow case, where a second visit reaches the same refusal — so an
    # object both passes find is coerced once and re-visited to no effect, and
    # the order the two rules fire in cannot matter. Verified differentially
    # against a literal two-walk transcription of normalize.go over the corpus
    # in nineteen document shapes; if that idempotence is ever weakened, split
    # this back into two walks.
    def self.normalize_person_ids(obj, embedded_people: false)
      case obj
      when Hash
        coerce_person_id(obj) if obj.key?("personable_type")
        coerce_embedded_person_ids(obj) if embedded_people
        obj.each_value { |v| normalize_person_ids(v, embedded_people: embedded_people) }
      when Array
        obj.each { |item| normalize_person_ids(item, embedded_people: embedded_people) }
      end
    end

    # The endpoints the reference runs the POSITIONAL pass over, and only those.
    #
    # +normalizeEmbeddedPeopleJSON+ is a function in the reference, not a layer.
    # It is called from +decodeGaugePayload+ (gauges.go:170, reached by every
    # gauge and needle body) and from the three notification decoders
    # (my_notifications.go:171, 281, 296). Nothing else in Go calls it, so
    # nothing else here runs it.
    #
    # WHY THIS GATE EXISTS AT ALL, which is a correction. The pass used to run
    # on every response body. Its two keys are the reference's two, but "creator"
    # and "participants" are not unique to the wrapper types: on
    # +UpcomingScheduleEntry+ they hold +UpcomingSchedulePerson+, whose +Id+ is a
    # plain int64 in the reference (client.gen.go:4194-4198), so a string id
    # there is a decode error in Go and became person 0 with a +system_label+
    # here — the SYSTEM ACTOR, on the field that says who acted, for a body the
    # reference refuses outright. +MyAssignment.assignees+ and
    # +DisableOutOfOfficeOutput.person+ are the same shape of mistake.
    #
    # Matched on the request path rather than an operation name because Go's own
    # boundary is the call site, and because +update_gauge_needle+ reaches
    # +decodeGaugePayload+ in the reference while passing no operation id here.
    #
    # Each pattern is anchored to the END of the URL's path, and only the path
    # is matched — never the host, never the query. An unanchored pattern over
    # the whole URL would let a base URL whose own path happened to contain
    # "/gauge_needles/" switch the pass on for every request.
    EMBEDDED_PEOPLE_PATHS = [
      %r{/my/readings\.json\z},                  # GetMyNotifications
      %r{/my/readings/bubble_ups\.json\z},       # GetBubbleUps
      %r{/gauge_needles/\d+(?:\.json)?\z},       # GetGaugeNeedle, UpdateGaugeNeedle (either spelling: a followed redirect may drop .json)
      %r{/projects/\d+/gauge/needles\.json\z},    # ListGaugeNeedles, CreateGaugeNeedle
      %r{/reports/gauges\.json\z}                 # ListGauges
    ].freeze

    # Whether +url+ is one of the reference's two normalization surfaces.
    def self.embedded_people_url?(url)
      path = begin
        URI.parse(url.to_s).path.to_s
      rescue URI::InvalidURIError
        return false
      end
      EMBEDDED_PEOPLE_PATHS.any? { |pattern| pattern.match?(path) }
    end

    # The people this object carries by POSITION rather than by type tag: its
    # "creator", and each element of its "participants" (normalize.go:86-95,
    # matched key for key).
    #
    # Only those two keys, and only their immediate shape — an object under
    # "creator", the object elements under "participants" — because the
    # reference names exactly these: they are the keys its wrapper types embed a
    # *Person under (Notification, Gauge, GaugeNeedle).
    #
    # NOT because the reference leaves other person ids as strings. It does not.
    # An earlier version of this comment said widening to "assignees" would
    # "coerce ids the reference leaves alone", and that is false about the
    # reference as a whole: Go spells the rule TWICE. This normalizer covers
    # creator/participants for the wrapper types whose Person.ID is a plain
    # int64, and Go's generated decoder covers every other person-valued field,
    # because generated.Person.Id is a types.FlexibleInt64. So Go's OBSERVABLE
    # answer at "assignees" is the number, reached by the other route.
    #
    # Ruby has no decoder on the generated path — +get+ returns a raw Hash — so
    # that second route does not exist here, and an "assignees" id that arrives
    # as a string stays one. That gap was measured on a write, and it is
    # deliberately NOT closed by widening this list: the faithful site is the
    # reader, field by field against the reference, because some person ids in
    # the model really are plain int64 there (TemplateLibraryConfirmationPerson)
    # and a blanket sweep would break them. It is closed at that reader:
    # {Services::Edits.person_ids} reads a string person id through
    # {Ids.person_from_wire}.
    def self.coerce_embedded_person_ids(obj)
      creator = obj["creator"]
      coerce_person_id(creator) if creator.is_a?(Hash)

      participants = obj["participants"]
      return unless participants.is_a?(Array)

      participants.each { |person| coerce_person_id(person) if person.is_a?(Hash) }
    end

    # One Person-shaped object's string id, by the reference's grammar.
    #
    # SIGNED DECIMAL, not Ruby's Integer(). That method detects a base from the
    # literal and tolerates surrounding space and underscores, so it read
    # "0x10" as 16, "0b11" as 3, "1_2" as 12 and " 7" as 7 where the reference
    # reads every one of them as a non-numeric sentinel and zeroes it. Worst of
    # the set is "010": the reference parses base 10 and gets 10, Ruby detected
    # octal and got 8 — not a refusal against an acceptance but two different
    # PEOPLE, either of which a caller could then mention.
    #
    # This runs before either composite sees the value, so the strict decoding
    # they do could never have seen the original: the normalizer had already
    # replaced it. Measured against strconv.ParseInt(s, 10, 64) over the shapes
    # above; the two agree everywhere else.
    #
    # Overflow is left as a String on purpose, which is what the reference does:
    # the id is out of range for the field, so the reader refuses it rather than
    # this silently substituting a sentinel. WHICH strings are overflows is
    # decided by Go's scan order and not by their shape — "18446744073709551616x"
    # is one and "18446744073709551615x" is a sentinel — so this reads them with
    # {Basecamp::Ids.parse_int}, which is that scan, and shares it with
    # {Basecamp::Ids.person_from_wire}: one rule, both person-id sites.
    def self.coerce_person_id(obj)
      raw = obj["id"]
      # An id that is already a number, or absent, is left alone — the guard the
      # reference keeps inside this function rather than at its callers
      # (normalize.go:41-44). Here it is also what makes the single walk above
      # safe: both of the reference's passes can reach the same object, and the
      # second visit has to be a no-op.
      return unless raw.is_a?(String)

      # Bounded by construction: this runs over EVERY decoded response, and a
      # body may be 50 MB, so a long digit run built an arbitrarily large
      # Integer here before anything decided to discard it. The scan refuses
      # past 64 bits within 20 digits and never converts the rest.
      parsed = Ids.parse_int(raw)
      case parsed
      when :syntax
        obj["system_label"] = raw
        obj["id"] = 0
      when :range
        nil # left as the string, for the reader to refuse
      else
        obj["id"] = parsed
      end
    end

    # @param config [Config] configuration settings
    # @param token_provider [TokenProvider, nil] OAuth token provider (deprecated, use auth_strategy)
    # @param auth_strategy [AuthStrategy, nil] authentication strategy
    # @param hooks [Hooks] observability hooks
    # @param faraday [#call, nil] called with the API Faraday::Connection as it
    #   is built; its adapter, TLS and proxy also carry a download's signed
    #   second hop (see {#get_signed_download} and {Client#initialize})
    # @param executor [#call, nil] the app's request executor (SPEC §13
    #   "Request Executor"); when given, every API request goes through it and
    #   this stack's auth, retry and transport step aside
    def initialize(config:, token_provider: nil, auth_strategy: nil, hooks: nil, faraday: nil, executor: nil)
      raise ArgumentError, "faraday must respond to #call" unless faraday.nil? || faraday.respond_to?(:call)

      @config = config
      @executor = executor
      @configure_faraday = faraday
      @auth_strategy = auth_strategy || BearerAuth.new(token_provider)
      @token_provider = token_provider || (@auth_strategy.is_a?(BearerAuth) ? @auth_strategy.token_provider : nil)
      @hooks = hooks || NoopHooks.new
      @faraday = build_faraday_client
      @signed_download = build_signed_download_client
      @fresh_after = FreshAfterJar.new
      @idempotency = Idempotency::Support.new
      @idempotency_probe = nil
      @idempotency_clock = -> { Time.now }
    end

    # @return [String] the configured base URL
    def base_url
      @config.base_url
    end

    # The read-your-writes jar this client's calls capture into and send
    # from (SPEC §13 "Read-Your-Writes Tokens"); see {Client#fresh_after}.
    # @return [FreshAfterJar]
    attr_reader :fresh_after

    # What this client knows about its API origin's handling of
    # Idempotency-Key (SPEC §13 "Idempotency Keys"), shared by its account
    # clients, held for its lifetime, never persisted.
    # @api private
    # @return [Idempotency::Support]
    attr_reader :idempotency

    # The probe a keyed create sends after an ambiguous failure while
    # support is unknown: called with the account id, it makes one
    # GetMyProfile through the generated method on this client. {Client}
    # installs it; without one there is no probe.
    # @api private
    attr_writer :idempotency_probe

    # The clock a minted key's time comes from (a callable answering a Time).
    # @api private
    attr_writer :idempotency_clock

    # One call's read-your-writes and idempotency state, decided once when
    # the call (one page of a walk) is built, before any retry or 401 replay:
    # - headers: what the SDK adds after its own headers and before the
    #   caller's (Fresh-After and its Cache-Control, a minted Idempotency-Key);
    # - key: the Idempotency-Key a keyed create sends, the caller's or minted;
    # - minted: the SDK minted that key (a refused one is resent without it).
    #   Every attempt carries exactly this key: configure may not touch it
    #   ({#configure_within_origin});
    # - probed: the call has sent its one probe. Nothing reaches a second
    #   today (support never returns to unknown, and a create retries only
    #   while honoured), so it states SPEC §13's "at most once per call"
    #   rather than enforcing it;
    # - probe: the call is the probe, which goes once and reads only support;
    # - tokens: the call is a read that carries the live tokens, read from
    #   the jar for each attempt ({#call_headers});
    # - capture: false for a request off the API origin, whose answer is not
    #   read, and for the probe, which captures nothing but support;
    # - observe: the call's answers say whether the origin honours keys (on
    #   the API origin);
    # - require: the freshness mode is :require on a read;
    # - read: the call is a GET or HEAD, the only methods that can be
    #   cache-only;
    # - cache_only: the call is a read and the request, as last prepared,
    #   carries only-if-cached: the caller's header at first, then whatever
    #   configure left ({#prepared}, {Http.cache_only?}). A cache-only answer
    #   captures nothing, says nothing of support, and never confirms require
    #   ({#captures?}, {#observes?}). A write carrying the header still
    #   reached the origin, so its answer is read like any other;
    # - sent: the Idempotency-Key the call's last prepared request went out
    #   with ({#prepared}): nil until one goes out, and nil again once the
    #   keyless resend has. The key an error carries.
    # @api private
    Call = Struct.new(:headers, :operation, :key, :minted, :probed, :probe, :capture, :observe,
      :require, :read, :cache_only, :tokens, :sent, keyword_init: true) do
      # The same call as the one request a refused minted key is resent as:
      # no key, nothing to probe for.
      def keyless
        dup.tap do |call|
          call.headers = headers.reject { |name, _| name.casecmp?("Idempotency-Key") }.freeze
          call.key = nil
          call.minted = false
        end
      end

      # The one seam every attempt passes once configure has run and before
      # the request enters the stack (SPEC §13 "Cache Policy and Reactive
      # Reads"): whether it is cache-only is read from its Cache-Control as
      # configure left it.
      # @param headers [Faraday::Utils::Headers] the prepared request's
      def prepared(headers)
        self.cache_only = Http.cache_only?(read, headers["Cache-Control"])
        self.sent = headers["Idempotency-Key"]&.dup
      end

      # Whether an answer to this call's last attempt is read for tokens.
      def captures?
        capture && !cache_only
      end

      # Whether an answer to this call's last attempt says what the origin
      # does with keys.
      def observes?
        observe && !cache_only
      end
    end

    # Performs a GET request.
    # @param path [String] URL path
    # @param params [Hash] query parameters
    # @param operation [String, nil] canonical operation ID; when given, the
    #   operation's declared retry block governs attempts (max as a ceiling on
    #   the configured cap) and retryable statuses (the declared retryOn set)
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @return [Response]
    # @param operation_info [OperationInfo, nil] the service call this request
    #   belongs to, handed to an app executor; the default stack ignores it
    def get(path, params: {}, operation: nil, request_options: nil, operation_info: nil)
      request(:get, path, params: params, operation: operation, request_options: request_options, \
        operation_info: operation_info)
    end

    # Performs a GET request to an absolute URL.
    # Used for endpoints not on the base API.
    #
    # This is the PUBLIC, general path and it credentials cross-origin for ONE
    # destination only: the exact Launchpad authorization URL
    # ({Basecamp::Security::LAUNCHPAD_AUTHORIZATION_URL}). Every other foreign
    # origin — including an endpoint-shaped URL such as
    # +https://evil.example/authorization.json+ — trips the same-origin guard, so
    # the bearer token only ever reaches Launchpad, the configured base URL, or
    # localhost. There is deliberately NO raw-string trusted-origin parameter: a
    # syntactically valid origin does not prove discovery provenance, so the ONE
    # legitimate cross-origin discovery destination goes through the narrow
    # {#get_authorization_document}, which derives its issuer from internal
    # discovery of the configured base URL rather than any caller argument.
    #
    # @param url [String] absolute URL
    # @param params [Hash] query parameters
    # @return [Response]
    def get_absolute(url, params: {})
      refuse_credentialed_absolute_under_executor!
      # A listed development host is exempt from HTTPS here; build_url still
      # holds it to the base URL's origin.
      Security.require_https_unless_localhost!(url, "absolute URL", \
        development_hosts: @config.development_http_hosts)

      allow_cross_origin = url == Security::LAUNCHPAD_AUTHORIZATION_URL
      request(:get, url, params: params, allow_cross_origin: allow_cross_origin)
    end

    # Fetches the credentialed authorization document (the fixed +authorization.json+
    # path). This is the ONE sanctioned cross-origin credential path besides
    # Launchpad, and the origin that receives the bearer token is NOT
    # caller-supplied.
    #
    # The issuer is derived HERE by running resource-first discovery (SPEC.md §16)
    # against this client's OWN configured base URL, then binding to whatever
    # issuer discovery selects and validates (RFC 8414 issuer binding). A soft
    # fallback fetches Launchpad's fixed URL; a hard discovery failure raises. The
    # request URL is CONSTRUCTED from the discovered issuer origin + the fixed path
    # (string concatenation, never URL re-parsing). Because no caller-supplied
    # config, origin, or path reaches this method, there is no public API through
    # which a forged issuer could redirect the credential to a foreign host —
    # discovery provenance is structural, not a claim about a passed-in object.
    #
    # @return [Response]
    # @raise [Oauth::DiscoverySelectionError] on a hard discovery failure
    # @raise [Basecamp::UsageError] when the discovered issuer is not an origin root
    def get_authorization_document
      refuse_credentialed_absolute_under_executor!
      result = Oauth.discover_from_resource(@config.base_url)
      if result.selected?
        issuer_origin = Security.require_origin_root!(result.issuer, "selected issuer origin")
        request(:get, "#{issuer_origin}/authorization.json", allow_cross_origin: true)
      else
        get_absolute(Security::LAUNCHPAD_AUTHORIZATION_URL)
      end
    end

    # Performs a POST request.
    # @param path [String] URL path
    # @param body [Hash, nil] request body
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @return [Response]
    # @param operation [String, nil] canonical operation id; tells an app
    #   executor whether the operation is declared idempotent. The default
    #   stack does not retry a mutation, whatever it is.
    # @param operation_info [OperationInfo, nil] see {#get}
    def post(path, body: nil, request_options: nil, operation: nil, operation_info: nil)
      request(:post, path, body: body, request_options: request_options, operation: operation, \
        operation_info: operation_info)
    end

    # Performs a PUT request.
    # @param path [String] URL path
    # @param body [Hash, nil] request body
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @return [Response]
    # @param operation [String, nil] see {#post}
    # @param operation_info [OperationInfo, nil] see {#get}
    def put(path, body: nil, request_options: nil, operation: nil, operation_info: nil)
      request(:put, path, body: body, request_options: request_options, operation: operation, \
        operation_info: operation_info)
    end

    # Performs a DELETE request.
    # @param path [String] URL path
    # @param params [Hash] query parameters, merged with any query the path carries
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @return [Response]
    # @param operation [String, nil] see {#post}
    # @param operation_info [OperationInfo, nil] see {#get}
    def delete(path, params: {}, request_options: nil, operation: nil, operation_info: nil)
      request(:delete, path, params: params, request_options: request_options, operation: operation, \
        operation_info: operation_info)
    end

    # Performs a POST request with raw binary data.
    # Used for file uploads (attachments).
    # @param path [String] URL path
    # @param body [String, IO, RequestBody] raw binary data
    # @param content_type [String] MIME content type
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @param operation [String, nil] see {#post}
    # @param operation_info [OperationInfo, nil] see {#get}
    # @return [Response]
    def post_raw(path, body:, content_type:, request_options: nil, operation: nil, operation_info: nil)
      RequestOptions.check!(request_options)
      url = build_url(path)
      if @executor
        execute_app(:post, url, raw_body: body, content_type: content_type, operation: operation, \
          operation_info: operation_info, request_options: request_options)
      else
        call = begin_call(:post, url, operation: operation, request_options: request_options)
        # A keyed create may retry (SPEC §13 "Idempotency Keys") when its
        # body can be sent again; one that opens once (a pipe) goes once,
        # and is never resent without its key either.
        body = RequestBody.coerce(body) unless body.is_a?(String)
        rereadable = body.is_a?(String) || body.rereadable?
        with_idempotency_key(call, resendable: rereadable) do |sending|
          if sending.key && rereadable
            request_with_retry(:post, url, body: body, raw_content_type: content_type, operation: operation, \
              request_options: request_options, call: sending)
          else
            single_request_raw(:post, url, body: body, content_type: content_type, attempt: 1, \
              request_options: request_options, call: sending)
          end
        end
      end
    end

    # Performs a PUT request with raw binary data.
    # Used for multipart uploads (e.g., account logo).
    # @param path [String] URL path
    # @param body [String, IO, RequestBody] raw binary data
    # @param content_type [String] MIME content type
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @param operation [String, nil] see {#post}
    # @param operation_info [OperationInfo, nil] see {#get}
    # @return [Response]
    def put_raw(path, body:, content_type:, request_options: nil, operation: nil, operation_info: nil)
      RequestOptions.check!(request_options)
      url = build_url(path)
      if @executor
        execute_app(:put, url, raw_body: body, content_type: content_type, operation: operation, \
          operation_info: operation_info, request_options: request_options)
      else
        single_request_raw(:put, url, body: body, content_type: content_type, attempt: 1, \
          request_options: request_options, call: begin_call(:put, url, operation: operation, \
          request_options: request_options))
      end
    end

    # SPEC §14's declared hop-1 retry set for downloads: a carve-out from the
    # ungoverned GET taxonomy (which retries all retryable 5xx, including 500).
    # Authoritative in BOTH directions, like an operation's declared retryOn.
    DOWNLOAD_RETRY_ON = [ 429, 502, 503, 504 ].freeze

    # Performs the authenticated hop-1 GET for the download flow (SPEC §14).
    #
    # Retries network errors plus the declared {DOWNLOAD_RETRY_ON} statuses —
    # never 500 — under the public max_retries total-attempt cap, which is
    # floored at one attempt on every path, not just this one (+max_retries: 0+
    # still sends one request). DownloadURL has no behavior-model entry, so the
    # policy is passed directly rather than looked up by operation.
    # @param url [String] absolute URL
    # @return [Response]
    def get_download(url, operation_info: nil)
      # download: true projects this flow's hooks and transport errors (SPEC
      # §9): the caller's URL can smuggle a signed query through the rewrite
      # into hop 1, and a transport error renders the URL it failed on. The
      # wire request keeps the query; only the renderings are projected.
      if @executor
        execute_app(:get, url, accept: nil, download: true, operation: "DownloadURL", operation_info: operation_info)
      else
        request_with_retry(:get, url, retry_on: DOWNLOAD_RETRY_ON, accept: nil, download: true, \
          call: begin_call(:get, url))
      end
    end

    # @api private
    # Sends a download's signed second hop (SPEC §14 "Hop Transports"): one
    # GET of +url+, verbatim, on the API connection's adapter, TLS and proxy
    # alone — none of its middleware, default headers or request options, and
    # never through an executor — bounded by the configured timeout. It
    # carries no credential, follows nothing, retries nothing and raises
    # nothing for a status: the caller judges the response, and scrubs any
    # transport error, which renders the signed URL.
    # @param url [String] the signed URL hop 1 redirected to
    # @return [Faraday::Response]
    def get_signed_download(url)
      @signed_download.run_request(:get, url, nil, nil) do |req|
        # The proxy the API connection would use for this URL: one the app
        # set on it, else the environment's for the storage host (its
        # no_proxy included) — never the API host's environment proxy.
        req.options.proxy = @faraday.proxy_for_request(url)
      end
    end

    # Fetches all pages of a paginated resource.
    # The first page is fetched eagerly, so pagination metadata (and any
    # page-1 error) surfaces at call time; later pages are fetched lazily
    # as enumeration demands them.
    # @param path [String] initial URL path
    # @param params [Hash] query parameters
    # @param max_items [Integer, nil] cap on items yielded across pages;
    #   nil or non-positive means no cap
    # @yield [Hash] each item from the response
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @return [ListEnumerator] metadata-carrying lazy enumerator
    def paginate(path, params: {}, operation: nil, max_items: nil, request_options: nil, operation_info: nil, &block)
      enum = paginated_enumerator(path, params: params, operation: operation, max_items: max_items, \
        request_options: request_options, operation_info: operation_info)
      block ? enum.each(&block) : enum
    end

    # Fetches all pages of a paginated resource, extracting items from a key.
    # Use this for endpoints that return objects like { "events": [...] }.
    # The first page is fetched eagerly; later pages are fetched lazily.
    # @param path [String] initial URL path
    # @param key [String] the key containing the array of items
    # @param params [Hash] query parameters
    # @param max_items [Integer, nil] cap on items yielded across pages;
    #   nil or non-positive means no cap
    # @yield [Hash] each item from the response
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @return [ListEnumerator] metadata-carrying lazy enumerator
    def paginate_key(path, key:, params: {}, operation: nil, max_items: nil, request_options: nil, operation_info: nil,
      &block)
      enum = paginated_enumerator(path, key: key, params: params, operation: operation, max_items: max_items, \
        request_options: request_options, operation_info: operation_info)
      block ? enum.each(&block) : enum
    end

    # Fetches a wrapped paginated resource, returning wrapper fields + lazy paginated items.
    # Use this for endpoints that return {wrapper_field: ..., key: [items]} on every page.
    # @param path [String] initial URL path
    # @param key [String] the key containing the array of paginated items
    # @param params [Hash] query parameters
    # @param max_items [Integer, nil] cap on items yielded across pages;
    #   nil or non-positive means no cap
    # @param request_options [RequestOptions, nil] per-call options carried to the transport (SPEC §13)
    # @return [Hash] wrapper fields merged with key => ListEnumerator of all items
    def paginate_wrapped(path, key:, params: {}, operation: nil, max_items: nil, request_options: nil,
      operation_info: nil)
      wrapper = nil
      events = paginated_enumerator(path, key: key, params: params, operation: operation, \
        max_items: max_items, request_options: request_options, operation_info: operation_info) do |first_data|
        # The wrapper is the same body the page items came out of, so it takes
        # the same rule: a null body is an empty wrapper, not a crash. This is
        # the site the previous null sweep did not reach — `nil.reject` raised
        # NoMethodError out of a public method where the reference reads a zero
        # value and reports no events.
        wrapper = wrapper_fields(first_data, key)
      end
      wrapper.merge(key => events)
    end

    # Sends an ExecutorRequest through this stack — auth and 401 refresh,
    # retry, request options and configure, Faraday beneath — and returns the
    # final response whatever its status. This is {DefaultExecutor#call}.
    #
    # Retry is today's: a GET marked idempotent runs the GET loop (governed by
    # its operation's declared retry block, or the download set for
    # DownloadURL); anything else is sent once, with the mutation path's single
    # replay after a refreshed 401. A transport failure that outlives the loop
    # raises its NetworkError.
    # @api private
    # @param request [ExecutorRequest]
    # @return [ExecutorResponse]
    def execute_default(request)
      method = request.method.to_s.downcase.to_sym
      options = request.request_options
      options = nil if options.nil? || options.empty?
      download = request.operation_id == "DownloadURL"
      response = begin
        if retrying_create?(request)
          # The one non-GET this stack retries (SPEC §13 "Idempotency Keys"),
          # with the key the request carries on every attempt.
          json = request.body.nil? || (json_bytes?(request) && !request.body.on_progress)
          request_with_retry(method, request.url, operation: request.operation_id, request_options: options, \
            body: json ? request.body&.read_all : request.body, base_headers: request.headers, \
            policy: executor_retry_policy(request), key: request.header("Idempotency-Key"))
        # A body with progress goes the streamed way even when it is JSON
        # bytes: progress is reported as the bytes go out, after the
        # request's guards, never up front by read_all.
        elsif request.body.is_a?(RequestBody) && (!json_bytes?(request) || request.body.on_progress)
          single_request_raw(method, request.url, body: request.body, content_type: nil, attempt: 1, \
            request_options: options, base_headers: request.headers)
        elsif method == :get && request.idempotent
          request_with_retry(method, request.url, operation: download ? nil : request.operation_id, \
            retry_on: download ? DOWNLOAD_RETRY_ON : nil, download: download, request_options: options, \
            base_headers: request.headers, policy: executor_retry_policy(request))
        else
          # JSON bytes with no progress to report: read_all is the bytes
          # themselves, with no side effect before the request's guards run.
          single_request(method, request.url, params: {}, body: request.body&.read_all, attempt: 1, \
            request_options: options, base_headers: request.headers)
        end
      rescue Basecamp::Error => e
        # A mapped status is handed back as the response it was; anything
        # else (a transport failure, a usage refusal) is the executor's error,
        # a keyed create's carrying its key as the default stack's does.
        e.instance_variable_get(:@executor_response) || raise(default_executor_error(e, request))
      end

      response.is_a?(ExecutorResponse) ? response : \
        ExecutorResponse.new(status: response.status, headers: response.headers, body: response.body.to_s)
    end

    # Reads ONE page of a link-paginated resource with exactly one request
    # (SPEC §8, "Single-Page Reads"): the page sibling of {#paginate}.
    #
    # With no continuation it sends the walk's own first request (path, query
    # params and any positive +page+); with one, it sends a GET to the
    # continuation verbatim and ignores +params+. The continuation is checked
    # before any request: it must be an absolute URL on the configured base
    # URL's origin, or {UsageError} is raised. The returned page's +next+ is the
    # response's Link rel="next" target resolved against the request URL; one
    # off the request's origin raises the same {ApiError} the walk raises.
    #
    # @param path [String] the walk's initial URL path
    # @param params [Hash] query parameters of the first request
    # @param operation [String, nil] canonical operation ID (retry policy and
    #   person-id decode)
    # @param continuation [String, nil] a previous page's +next+; nil or empty
    #   reads the first page
    # @param request_options [RequestOptions, nil] per-call options for the one request (SPEC §13)
    # @param operation_info [OperationInfo, nil] see {#get}
    # @return [Page] this page's items, continuation and X-Total-Count
    # @raise [UsageError] when the continuation is not an absolute same-origin URL
    def read_page(path, params: {}, operation: nil, continuation: nil, request_options: nil, operation_info: nil)
      read_one_page(path, key: nil, params: params, operation: operation, continuation: continuation, \
        request_options: request_options, operation_info: operation_info).last
    end

    # Reads ONE page of a wrapped link-paginated resource: the page sibling of
    # {#paginate_wrapped}. Same request rules as {#read_page}.
    #
    # @param path [String] the walk's initial URL path
    # @param key [String] the key containing the array of paginated items
    # @param params [Hash] query parameters of the first request
    # @param operation [String, nil] canonical operation ID
    # @param continuation [String, nil] a previous page's continuation
    # @param request_options [RequestOptions, nil] per-call options for the one request (SPEC §13)
    # @param operation_info [OperationInfo, nil] see {#get}
    # @return [Hash] this response's wrapper fields merged with key => {Page}
    # @raise [UsageError] when the continuation is not an absolute same-origin URL
    def read_page_wrapped(path, key:, params: {}, operation: nil, continuation: nil, request_options: nil,
      operation_info: nil)
      data, page = read_one_page(path, key: key, params: params, operation: operation, continuation: continuation, \
        request_options: request_options, operation_info: operation_info)
      wrapper_fields(data, key).merge(key => page)
    end

    # The parsed Retry-After for a response some other path is mapping itself
    # (the download hops in Client), so its error carries the same value the
    # retry loop reads here — populated at every status (SPEC §6).
    #
    # @param value [String, nil] the raw Retry-After header value
    # @return [Integer, nil] seconds, or nil when absent or malformed
    def parse_retry_after_header(value)
      parse_retry_after(value)
    end

    private

    # Shared paginator core behind paginate/paginate_key/paginate_wrapped.
    # Eagerly fetches page 1 (so ListMeta#total_count is available
    # immediately), then returns a ListEnumerator that yields the captured
    # first page and follows Link headers lazily. When key is nil each page
    # body is a bare item array; otherwise items live under key. Yields the
    # parsed first-page body when a block is given (paginate_wrapped uses it
    # to capture the wrapper fields).
    #
    # meta.truncated is finalized during enumeration: set when max_items
    # drops items or leaves a next Link unfetched, or when the max_pages
    # safety cap stops with a next Link still present. A cap landing exactly
    # on the final item of the last page is not truncation.
    #
    # Re-enumerating restarts pagination from the base URL: the eagerly
    # fetched first page is served from memory on the first pass only, and
    # later passes refetch every page, so each pass is a consistent
    # snapshot rather than a hybrid of captured and current data.
    #
    # request_options ride on every page request, including the refetches a
    # re-enumeration makes; they are checked once, before the first hook.
    def paginated_enumerator(path, params:, operation:, max_items:, key: nil, request_options: nil, operation_info: nil)
      RequestOptions.check!(request_options)
      max_items = nil if max_items && max_items <= 0
      single_page = single_page_selected?(params)
      params = page_query(params)
      base_url = build_url(path)
      @hooks.on_paginate(base_url, 1)
      first_response, first_data = fetch_first_page(base_url, params: params, operation: operation, \
        request_options: request_options, operation_info: operation_info)
      yield first_data if block_given?
      first_items = extract_page_items(first_data, key: key, page: 1)

      meta = ListMeta.new(total_count: parse_total_count(first_response.headers))
      first_pass = true

      ListEnumerator.new(meta) do |yielder|
        if first_pass
          first_pass = false
          response = first_response
          items = first_items
        else
          @hooks.on_paginate(base_url, 1)
          response, data = fetch_first_page(base_url, params: params, operation: operation, \
            request_options: request_options, operation_info: operation_info)
          items = extract_page_items(data, key: key, page: 1)
          meta.restart!(total_count: parse_total_count(response.headers))
        end

        yielded = 0
        page = 1
        # A link resolves against where the page came from: the request URL,
        # or the final URL an app executor reports after following a redirect.
        url = base_url

        loop do
          next_link = parse_next_link(response.headers["Link"])

          # A pinned page is the whole answer (SPEC §8): this pass yields that
          # page and stops, so a next link we deliberately do not follow is
          # what makes the result truncated. Recorded before the yields for the
          # same reason as the capping case below.
          meta.mark_truncated! if single_page && next_link

          capped = false
          items.each_with_index do |item, index|
            # A followed bare-array page is decoded item by item as each is
            # KEPT: the reference trims a followed page to the cap before it
            # decodes anything (client.go:604-631), so an item past the cap is
            # never decoded there. Page 1 was decoded whole in parse_page.
            PersonIdSites.decode_item!(item, operation) if page > 1 && key.nil?
            yielded += 1
            capped = max_items && yielded >= max_items
            # Truncation is recorded before the capping yield: consumers like
            # first/take cancel the producer at that yield, and the metadata
            # must already be accurate once the capped item is delivered.
            meta.mark_truncated! if capped && (index < items.size - 1 || next_link)
            yielder << item
            break if capped
          end
          break if capped
          break if single_page
          break if next_link.nil?

          # SPEC §8: resolve against the URL that answered, check the origin
          # against the URL requested for this page (the first URL, then each
          # followed next URL), never a post-redirect one.
          next_url = resolve_next_link!(response.url || url, next_link, origin: url)

          if page >= @config.max_pages
            meta.mark_truncated!
            break
          end

          page += 1
          @hooks.on_paginate(next_url, page)
          response, _, items = fetch_followed_page(next_url, page: page, operation: operation, key: key, \
            request_options: request_options, operation_info: operation_info)
          url = next_url
        end
      end
    end

    # The walk's first request, shared by the walk and the page read so the two
    # cannot disagree about what page 1 is: the operation's GET of the URL
    # built from the walk's path, and the whole-page parse and person-id decode
    # the reference gives a first page. The +on_paginate+ hook is the walk's
    # alone (SPEC §8: a page read never fires it), so the walk fires it before
    # calling this.
    # @return [Array(Response, Object)] response, parsed body
    def fetch_first_page(url, params:, operation:, request_options: nil, operation_info: nil)
      response = get(url, params: params, operation: operation, request_options: request_options, \
        operation_info: operation_info)
      [ response, parse_page(response, page: 1, operation: operation) ]
    end

    # A followed page's request, shared by the walk and a continuation read.
    # No whole-page decode (operation: nil): see PersonIdSites.decode_item!. A
    # wrapped listing decodes every item under its key here, before any cap
    # trims them, as timeline.go:444-465 does; a bare array is decoded item by
    # item by the caller, which the walk does only for the items it keeps.
    # @return [Array(Response, Object, Array)] response, parsed body, items
    def fetch_followed_page(url, page:, operation:, key:, request_options: nil, operation_info: nil)
      response = get(url, operation: operation, request_options: request_options, operation_info: operation_info)
      data = parse_page(response, page: page, operation: nil)
      items = extract_page_items(data, key: key, page: page)
      items.each { |item| PersonIdSites.decode_item!(item, operation, key: key) } if key
      [ response, data, items ]
    end

    # Resolves a raw Link rel="next" target against the URL the response
    # answered (+request_url+; callers pass {Response#url}, which is the
    # request URL unless the transport followed a redirect) and refuses one off
    # +origin+, the REQUEST's origin — the check the walk makes before
    # following a link and the page read makes before handing one out.
    # @return [String] the absolute next-page URL
    # @raise [ApiError] when the resolved URL is not same-origin with +origin+
    def resolve_next_link!(request_url, raw_next_link, origin:)
      next_url = Security.resolve_url(request_url, raw_next_link)
      unless Security.same_origin?(next_url, origin)
        raise Basecamp::ApiError.new(
          "Pagination Link header points to different origin: #{Security.truncate(next_url)}"
        )
      end

      next_url
    end

    # SPEC §8 readPage: one request, either the walk's first request or a GET
    # to a validated continuation, then this page's items, continuation and
    # total count.
    # @return [Array(Object, Page)] the parsed body (for wrapper fields) and the page
    def read_one_page(path, key:, params:, operation:, continuation:, request_options:, operation_info:)
      RequestOptions.check!(request_options)
      if continuation.nil? || continuation == ""
        url = build_url(path)
        params = page_query(params)
        response, data = fetch_first_page(url, params: params, operation: operation, \
          request_options: request_options, operation_info: operation_info)
        items = extract_page_items(data, key: key, page: 1)
      else
        url = validate_continuation!(continuation, first_url: build_url(path))
        response, data, items = fetch_followed_page(url, page: "continued", operation: operation, key: key, \
          request_options: request_options, operation_info: operation_info)
        if key
          # The walk never reads a followed page's wrapper, but a page read
          # returns it, so its own person-id sites are decoded as page 1's are.
          # A shallow copy without the key: the items were decoded above.
          PersonIdSites.decode!(wrapper_fields(data, key), operation)
        else
          items.each { |item| PersonIdSites.decode_item!(item, operation) }
        end
      end

      # SPEC §8 step 5: resolve against the URL that answered, check the
      # origin against the URL this read requested.
      raw_next = parse_next_link(response.headers["Link"])
      next_url = raw_next && resolve_next_link!(response.url || url, raw_next, origin: url)
      [ data, Page.new(items: items, next_continuation: next_url, total_count: parse_page_total_count(response.headers)) ]
    end

    # A continuation is caller-held input, so it is checked before any request:
    # an absolute URL (scheme and host) on the configured base URL's origin.
    # No localhost carve-out — credentials go only where the client was
    # configured to send them. Its path must also be +first_url+'s, the first
    # request this call's path parameters build (SPEC §8 step 2c), so one
    # saved from another list, operation or account is not read as this one.
    # @return [String] the continuation, unchanged
    # @raise [UsageError] otherwise
    def validate_continuation!(continuation, first_url:)
      uri = continuation.is_a?(String) ? URI.parse(continuation) : nil
      absolute = uri && !uri.scheme.to_s.empty? && !uri.host.to_s.empty?
      unless absolute && Security.same_origin?(continuation, @config.base_url)
        raise Basecamp::UsageError.new(
          "Page continuation must be an absolute URL on the configured base URL's origin: " \
          "#{Security.truncate(continuation.to_s)}"
        )
      end

      expected_path = URI.parse(first_url).path
      if uri.path == expected_path
        continuation
      else
        raise Basecamp::UsageError.new(
          "Page continuation is for another list: its path #{Security.truncate(uri.path)} " \
          "is not this call's #{expected_path}"
        )
      end
    rescue URI::Error
      raise Basecamp::UsageError.new("Page continuation is not a valid URL: #{Security.truncate(continuation.to_s)}")
    end

    # The fields of a wrapped page other than its paginated key; a non-object
    # body is an empty wrapper, not a crash.
    def wrapper_fields(data, key)
      data.is_a?(Hash) ? data.reject { |k, _| k == key } : {}
    end

    # Reports whether the outgoing query pins a single page (SPEC §8).
    #
    # The query parameters are the authority: `page` reaches the wire only when
    # the caller passed it, so reading it back here needs no extra plumbing
    # through every generated service method. `to_i` rather than an Integer
    # check so a string-typed "3" selects page 3 instead of silently walking
    # the collection from there.
    # @param params [Hash, nil] the outgoing query parameters
    # @return [Boolean]
    def single_page_selected?(params)
      page = params && (params[:page] || params["page"])
      page.respond_to?(:to_i) && page.to_i.positive?
    end

    # The query the walk's first request sends, for the walk and the page read
    # alike: a non-positive `page` pins nothing, so it stays off the wire
    # rather than reaching the server as page=0 (SPEC §8 step 1). A positive
    # one is sent as given.
    def page_query(params)
      single_page_selected?(params) ? params : (params || {}).reject { |k, _| k.to_s == "page" }
    end

    # Parses a pagination page body: size check, JSON parse, person-ID
    # normalization, then the operation's typed person-id decode of the whole
    # page, with page-numbered error context. The whole-page decode is for
    # page 1, which the reference decodes through Parse<Op>Response; a followed
    # page passes operation: nil and is decoded per item by the caller.
    def parse_page(response, page:, operation:)
      Security.check_body_size!(response.body, Security::MAX_RESPONSE_BODY_BYTES)
      data = JSON.parse(response.body)
      Http.normalize_person_ids(data, embedded_people: response.embedded_people)
      PersonIdSites.decode!(data, operation)
    rescue JSON::ParserError => e
      # +cause+ carries the parser's own error, not just its message (#750). The
      # message says what happened; the slot is what a caller can act on, and it
      # is the same answer Go reaches through errors.As and Kotlin and Swift
      # through their decodeFailure slot. Passed explicitly rather than left to
      # Ruby's implicit +$!+ chaining because Basecamp::Error defines its own
      # +cause+ reader.
      raise Basecamp::ApiError.new(
        "Failed to parse paginated response (page #{page}): #{Security.truncate(e.message)}",
        cause: e
      )
    end

    # Extracts the item array from a parsed page body: the body itself for
    # bare-array pagination, or the named key's array otherwise.
    def extract_page_items(data, key:, page:)
      if key.nil?
        # Bare-array pagination, so the body must BE the array. It was returned
        # verbatim, and the caller's loop then did `items.each_with_index` on
        # it: a scalar, a boolean or a null body raised NoMethodError out of a
        # public list method, and an object returned its key/value pairs as
        # though they were records. An empty object was the worst of the set,
        # because it silently paginated to zero items — a composite that reads
        # "no rows" as "nothing exists" then reports absent what it never
        # managed to read.
        # A null body is an EMPTY page, not a malformed one. The reference
        # decodes JSON `null` into a slice as the nil slice with no error, so a
        # listing that comes back null is "no rows" there. Rejecting it turned
        # that into an ApiError and, for Campfire discovery, into a failed read
        # where the contract has an empty one.
        return [] if data.nil?

        unless data.is_a?(Array)
          raise Basecamp::ApiError.new(
            # The CLASS only. ReadErrors.describe appends up to 500 bytes of the
            # value, and here the value is a whole paginated page — customer
            # data in an exception message, which travels into logs and bug
            # reports. The shape is what a caller needs; the contents are not.
            "Paginated response (page #{page}) is #{data.class}, not a list",
            hint: "This operation paginates over a bare JSON array; a body of another shape cannot be read.",
            retryable: false
          )
        end

        data
      else
        # Same rule as the bare-array branch above: the reference decodes JSON
        # `null` as the zero value, so a null body is an empty page rather than
        # a malformed one — and anything that is not an object cannot be asked
        # for a key at all. `data.key?` raised NoMethodError on nil and on a
        # scalar, and TypeError on an array, straight out of a public method.
        return [] if data.nil?

        unless data.is_a?(Hash)
          raise Basecamp::ApiError.new(
            "Paginated response (page #{page}) is #{data.class}, not an object",
            hint: "This operation paginates over the #{key.inspect} key of a JSON object; " \
                  "a body of another shape cannot be read.",
            retryable: false
          )
        end

        unless data.key?(key)
          warn "[Basecamp SDK] paginate: expected key '#{key}' not found in response (page #{page})"
        end
        items = data[key]
        # The VALUE at the key takes the same rule as the envelope above, and
        # the guard added with that one stopped a line short. A scalar or a
        # boolean here reached the caller's `each_with_index` as a native
        # exception out of a public method, and an OBJECT paginated over its
        # key/value pairs as though they were records — which is the hazard this
        # method's own comment writes down for the bare-array branch, live one
        # `else` away from it.
        return [] if items.nil?

        unless items.is_a?(Array)
          raise Basecamp::ApiError.new(
            "Paginated response (page #{page}) has a #{items.class} at #{key.inspect}, not a list",
            hint: "This operation paginates over the #{key.inspect} key of a JSON object; " \
                  "a value of another shape cannot be read.",
            retryable: false
          )
        end

        items
      end
    end

    # Parses the X-Total-Count header for a page read (SPEC §8 step 6): a
    # non-negative decimal integer — ASCII digits, optionally surrounded by
    # whitespace — or nil when the header is absent or anything else (a sign,
    # a "_" separator, junk, an overflow). Unlike {#parse_total_count}, which
    # ListMeta reads, nil and 0 stay apart: a page read tells "absent" from
    # "empty".
    def parse_page_total_count(headers)
      raw = headers["X-Total-Count"] || headers["x-total-count"]
      digits = raw.is_a?(String) && raw.b[/\A\s*(\d+)\s*\z/n, 1]
      count = digits && Ids.bounded_decimal(digits, signed: false)
      count.is_a?(Integer) ? count : nil
    end

    # Parses the X-Total-Count header, returning 0 when absent or malformed.
    def parse_total_count(headers)
      raw = headers["X-Total-Count"] || headers["x-total-count"]
      return 0 unless raw.is_a?(String)

      # The reference reads this with Atoi, which takes a signed decimal and
      # returns 0 on anything else — so a negative, an overflow or a padded
      # value is 0 there and was the number itself here. And nothing caps a
      # HEADER: the body has a 50 MB ceiling, so this was the LESS defended of
      # the sites the person-id sweep hardened, reached on the first response of
      # every paginated call.
      count = Ids.bounded_decimal(raw)
      count.is_a?(Integer) && count.positive? ? count : 0
    end

    def build_faraday_client
      Faraday.new(url: @config.base_url) do |f|
        f.options.timeout = @config.timeout
        f.options.open_timeout = 10
        # :json, except that a body that reads (a RequestBody's stream, an
        # IO) is sent as its bytes, whatever its Content-Type says.
        f.use JsonUnlessStream
        f.response :raise_error
        f.adapter Faraday.default_adapter
        # The app's hook runs last, so a middleware it adds sits inside the
        # SDK's (after :json encoding and the owned headers, before the
        # adapter) and sees the final request and env.request.context; an
        # f.adapter call here replaces the default one set above.
        @configure_faraday&.call(f)
      end
    end

    # Stands in for the API connection's adapter class: Faraday's builder takes
    # an adapter as a class plus its arguments, and the app's handler already
    # holds both (args, kwargs and block, none readable), so this builds
    # theirs. The handler is rebuilt, not shared: hop 2 gets its own adapter
    # instance, configured exactly as the app configured the API's.
    class SignedDownloadAdapter
      def self.new(app, handler)
        handler.build(app)
      end
    end
    private_constant :SignedDownloadAdapter

    # Keeps a signed URL's query byte for byte. Faraday otherwise decodes a
    # request's query into params and re-encodes it, which sorts keys, folds
    # repeats and re-escapes — any of which breaks a signature over it.
    module VerbatimQuery
      KEY = "query"

      def self.decode(query)
        query.nil? || query.empty? ? {} : { KEY => query }
      end

      def self.encode(params)
        params[KEY]
      end
    end
    private_constant :VerbatimQuery

    # Hop 2's connection, built up from nothing rather than copied and
    # stripped, so a request-level layer could reach it only by being added
    # here: the API connection's adapter (as the app's faraday: callable left
    # it, or the default under an executor) and its TLS options, and nothing
    # else — no middleware, no default headers (which can hold an app's
    # credential), no params, no request options, and never a second run of
    # the app's callable. Connection.new, not Faraday.new, so
    # Faraday.default_connection_options stays out too. Its proxy is chosen per
    # request (get_signed_download).
    def build_signed_download_client
      adapter = @faraday.builder.adapter
      Faraday::Connection.new(nil, ssl: @faraday.ssl.dup) do |f|
        f.options.timeout = @config.timeout
        f.options.open_timeout = @config.timeout
        f.options.params_encoder = VerbatimQuery
        f.adapter SignedDownloadAdapter, adapter
      end
    end

    def request(method, path, params: {}, body: nil, allow_cross_origin: false, operation: nil, request_options: nil,
      operation_info: nil)
      RequestOptions.check!(request_options)
      url = build_url(path, allow_cross_origin: allow_cross_origin)

      if @executor
        return execute_app(method, url, params: params, json_body: body, operation: operation, \
          operation_info: operation_info, request_options: request_options)
      end

      call = begin_call(method, url, operation: operation, request_options: request_options)
      # Mutations don't retry on 429/5xx to avoid duplicating data. A mutation
      # declared naturally idempotent (CreateStreamTicket) should retry per its
      # operation metadata instead; routing it here is tracked in #901. The one
      # mutation that may retry is a keyed create (SPEC §7 Gate 2, §13): it
      # runs the retry loop, which reads at each decision whether the origin
      # honours keys, and every attempt carries the one key, so a resend
      # cannot create twice. The probe is a GET sent once.
      response = with_idempotency_key(call) do |sending|
        if (method == :get && !sending.probe) || sending.key
          request_with_retry(method, url, params: params, body: body, allow_cross_origin: allow_cross_origin, \
            operation: operation, request_options: request_options, call: sending)
        else
          # The probe is one request: a 401 on it is its answer, so no token
          # refresh and no replay (SPEC §13 "Probe on ambiguity").
          single_request(method, url, params: params, body: body, attempt: 1, \
            allow_cross_origin: allow_cross_origin, request_options: request_options, call: sending, \
            refresh_replay: !sending.probe)
        end
      end
      require_fresh!(call, response)
    end

    JSON_CONTENT_TYPE = %r{\Aapplication/(vnd\..+\+)?json\s*(;|\z)}i

    def json_bytes?(request)
      request.body.bytes? && request.body.content_type.to_s.match?(JSON_CONTENT_TYPE)
    end

    # Whether resending a request after a lost answer is safe: SPEC §7's
    # method set, or the operation's declared idempotent trait.
    def idempotent_request?(method, operation)
      %i[get head put delete].include?(method) || !Http.operation_metadata(operation)&.dig("idempotent").nil?
    end

    # Whether a POST carries an Idempotency-Key (SPEC §13 "Idempotency
    # Keys"): a named operation, the app's own included, that Gate 2 does not
    # already make retryable.
    def keyed_operation?(method, operation)
      method == :post && !operation.to_s.empty? && !idempotent_request?(method, operation)
    end

    # Builds a call's state (see {Call}) for a request to +url+. Run once per
    # call (per page of a walk), outside the retry and 401 replay loops, so
    # every attempt carries the same key. The tokens are read per attempt
    # ({#call_headers}).
    def begin_call(method, url, operation: nil, request_options: nil)
      options = request_options || RequestOptions::EMPTY
      read = %i[get head].include?(method)
      cache_only = Http.cache_only?(read, caller_header(options, "Cache-Control"))
      # The probe (SPEC §13 "Probe on ambiguity") carries no Fresh-After and
      # captures nothing but support.
      probe = Idempotency.probing?
      # SPEC §13 "Capture": only the API origin's answers are read for
      # tokens, Freshness and support. This stack follows no redirect on an
      # API request, so the request's URL is the hop's; the download's
      # storage hop runs without a call and reads nothing.
      on_origin = Security.same_origin?(url, @config.base_url)
      headers = {}
      # SPEC §13 "Attach": reads on the API origin, unless cache-only or omit.
      tokens = read && !cache_only && !probe && options.freshness != :omit && on_origin

      # SPEC §13 "The key": the caller's, sent as given, or one minted here,
      # once per call, outside the retry and 401 replay loops.
      keyed = keyed_operation?(method, operation)
      key = keyed ? caller_header(options, "Idempotency-Key") : nil
      minted = keyed && key.nil?
      key = headers["Idempotency-Key"] = Idempotency.mint(now: @idempotency_clock.call) if minted

      Call.new(headers: headers.freeze, operation: operation, key: key,
        minted: minted, probed: false, probe: probe, capture: on_origin && !probe,
        observe: on_origin, require: read && !probe && options.freshness == :require,
        read: read, cache_only: cache_only, tokens: tokens)
    end

    # The headers one attempt of +call+ adds after the SDK's own and before
    # the caller's: its key, and on a read the tokens live now, so a retry
    # carries one an earlier attempt earned and never an expired one. The SDK
    # sets no Cache-Control of its own, so no-cache goes with the tokens; a
    # caller's Fresh-After or Cache-Control replaces the SDK's.
    def call_headers(call)
      outgoing = call.tokens ? @fresh_after.outgoing : nil
      outgoing ? call.headers.merge("Fresh-After" => outgoing, "Cache-Control" => "no-cache") : call.headers
    end

    # A caller header's value, its name matched case-insensitively.
    def caller_header(options, name)
      options&.headers&.find { |key, _| key.casecmp?(name) }&.last
    end

    # What a response says back to the call that sent it, read before
    # anything decodes or maps it, whatever its status: its Fresh-After into
    # the jar, and whether the origin honours Idempotency-Key. revalidated: a 2xx an app
    # executor's cache made of a 304, which withdraws no support.
    def settle(call, headers, status, revalidated: false)
      if call&.observes? && headers.respond_to?(:each)
        headers = Faraday::Utils::Headers.new.update(headers) unless headers.is_a?(Faraday::Utils::Headers)
        @fresh_after.capture(headers["Fresh-After"]) if call.captures?
        @idempotency.observe(status, headers, revalidated: revalidated)
      end
    end

    # The response headers of a Faraday status error, or nil for a transport
    # failure that has none.
    def settle_failure(call, failure)
      settle(call, failure.response[:headers], failure.response[:status]) \
        if call && failure.respond_to?(:response) && failure.response
    end

    # A 409 answering a keyed create whose first attempt is still running: it
    # is retried like a 503, its Retry-After honoured (SPEC §13 "Retry"). Any
    # other 409 stays final.
    def in_progress?(error, key)
      !key.nil? && error.http_status == 409 && error.instance_variable_get(:@body_code) == Idempotency::IN_PROGRESS
    end

    # SPEC §13 freshness mode require: a read that succeeded fails unless the
    # server answered Freshness: fresh. A cache-only read, and one answered
    # off the API origin, always fails (unknown): neither answer is the
    # origin's to confirm. Run once the call's retries are done, so
    # the read is never resent.
    def require_fresh!(call, response)
      if call&.require
        freshness = call.captures? && on_api_origin?(response) ? response.headers["Freshness"] : nil
        unless freshness == "fresh"
          raise NotConfirmedError.new(freshness: freshness == "stale" ? freshness : "unknown",
            http_status: response.status)
        end
      end
      response
    end

    # Whether a response answered from the API origin: one reporting no final
    # URL answered where it was sent, which begin_call already judged.
    def on_api_origin?(response)
      url = reply_url(response)
      url.nil? || Security.same_origin?(url, @config.base_url)
    end

    # One call (one page of a walk) through the app's executor (SPEC §13
    # "Request Executor"): build the request, hand it over once, map what
    # comes back. No auth, no retry, no redirect policy; hooks fire once
    # around the execute, with attempt 1. A keyed create's refused minted
    # key is the one exception: the SDK hands the executor a second request,
    # without the key (SPEC §13 "Refusals").
    def execute_app(method, url, params: {}, json_body: nil, raw_body: nil, content_type: nil,
      accept: "application/json", download: false, operation: nil, operation_info: nil, request_options: nil)
      RequestOptions.check!(request_options)
      options = request_options || RequestOptions::EMPTY
      if options.configure
        raise Basecamp::UsageError.new("request_options configure is not available with an app executor", \
          hint: "configure mutates the default executor's Faraday request, which an app executor never builds; " \
                "read the call's request options in the executor instead.")
      end

      body = if raw_body
        RequestBody.coerce(raw_body).with_content_type(content_type)
      elsif !json_body.nil?
        RequestBody.bytes(::JSON.generate(json_body), content_type: "application/json")
      end

      call = begin_call(method, url, operation: operation, request_options: options)
      response = with_idempotency_key(call, resendable: body.nil? || body.bytes? || body.rereadable?) do |sending|
        execute_app_once(method, url, sending, params: params, body: body, accept: accept, download: download, \
          operation: operation, operation_info: operation_info, options: options)
      end
      require_fresh!(call, response)
    end

    # One request through the app's executor, for {#execute_app}.
    def execute_app_once(method, url, call, params:, body:, accept:, download:, operation:, operation_info:, options:)
      pair = RequestPair.new(@hooks)
      headers = { "User-Agent" => USER_AGENT }
      headers["Accept"] = accept if accept
      headers["Content-Type"] = body.content_type if body&.content_type
      headers.merge!(call_headers(call))
      # A plain Hash: a caller header replaces the SDK's of the same name in
      # any case (Fresh-After, Cache-Control, Idempotency-Key), not beside it.
      options.headers.each do |name, value|
        headers.delete_if { |key, _| key.casecmp?(name) }
        headers[name] = value
      end

      # A keyed create built while the origin honours keys is idempotent to
      # the executor, and its policy is the operation's declared retry block
      # (SPEC §13 "Idempotency Keys", §7 Gate 2).
      honoured_create = !call.key.nil? && @idempotency.honoured?
      idempotent = idempotent_request?(method, operation) || honoured_create
      request = ExecutorRequest.new(
        operation: operation_info, operation_id: operation, method: method.to_s.upcase,
        url: executor_url(url, params), headers: headers.freeze, body: body,
        idempotent: idempotent,
        retry_policy: RetryPolicy.for(operation, method: method.to_s.upcase,
          idempotent: idempotent, cap: @config.max_retries,
          base_delay: @config.base_delay, confirmed_create: honoured_create),
        request_options: options
      )
      info = RequestInfo.new(method: request.method, url: download ? Security.display_url(url) : url, attempt: 1)
      pair.start(info)
      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      # No configure runs under an app executor: the request goes out with
      # the call's key, or none on the keyless resend.
      call.sent = call.key
      reply, error = call_executor(request, download: download)
      # Read before the reply is mapped, whatever its status (SPEC §13
      # "Capture"); a reply that is no response has nothing to read. An
      # answer the executor reports from another origin (a redirect it
      # followed) is neither captured nor read for support.
      if !error && reply.respond_to?(:headers) && reply.headers.is_a?(Hash) && reply.respond_to?(:status) && \
          reply.status.is_a?(Integer) && on_api_origin?(reply)
        # not_modified counts on a GET answered 2xx only, as for the hooks
        # (revalidated?): a write's 2xx withdraws support whatever it says.
        settle(call, reply.headers, reply.status,
          revalidated: request.method == "GET" && reply.status.between?(200, 299) && \
            ExecutorResponse.not_modified?(reply))
      end
      response, error = executor_reply(reply, url, request, download: download) unless error
      duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time
      pair.on_request_end(info, RequestResult.new(
        status_code: response&.status || (error&.http_status if reply), duration: duration, error: error,
        retry_after: error.is_a?(Basecamp::Error) ? error.retry_after : nil,
        from_cache: revalidated?(request, response, reply)
      ))
      raise error, cause: nil if error && download
      raise error if error

      response
    rescue Exception => e # rubocop:disable Lint/RescueException -- ends the request, then re-raised
      pair&.abandon(e)
      raise
    end

    # The executor's outcome as [reply, error] (SPEC §13 "Responses are
    # mapped as today"). Only the outcomes §13 defines are translated:
    # CacheMiss is cache_miss and Timeout (or ::Timeout::Error) a retryable
    # network error. A
    # Basecamp::Error (a wrapped DefaultExecutor's verdict) passes as itself,
    # and so does any other error: the executor's own failures are the app's,
    # so the caller and on_request_end get the instance it raised, not
    # wrapped, copied or re-rendered. Download hop 1 is the exception (§9,
    # §14): the executor may have followed the redirect to the signed URL,
    # which a transport error renders, so anything but the typed outcomes is
    # the fixed network error, holding nothing of the executor's.
    #
    # The shape is all the client can read: a wrapped DefaultExecutor's token
    # provider or auth strategy raising a ::Timeout::Error reads as Timeout
    # too, since nothing outside the executor says whose code raised it.
    #
    # Only StandardError is rescued: Ruby's cancellation (Timeout.timeout,
    # Thread#raise of a non-StandardError, Thread#kill) propagates unwrapped.
    def call_executor(request, download:)
      [ @executor.call(request), nil ]
    rescue Executor::CacheMiss => e
      [ nil, Basecamp::CacheMissError.new(cause: e) ]
    rescue Executor::Timeout, ::Timeout::Error => e
      # Ruby's own word for giving up waiting (Net::OpenTimeout,
      # Net::ReadTimeout and Net::WriteTimeout are kinds of it) is read as
      # Executor::Timeout (SPEC §13 "Also read as an outcome"). The caller's
      # Timeout.timeout(n) around the call, with no class given, is its
      # cancellation and unwinds past this rescue (not as a StandardError);
      # Timeout.timeout(n, Timeout::Error) raises in-thread and lands here.
      [ nil, download ? Basecamp::NetworkError.new("Request timed out") : Basecamp::NetworkError.new("Request timed out", cause: e) ]
    rescue Basecamp::Error => e
      [ nil, e ]
    rescue StandardError => e
      [ nil, download ? Basecamp::NetworkError.new : e ]
    end

    # An executor's reply as [Response, nil] or [nil, mapped error]. Statuses
    # map as the default stack's do: 4xx and 5xx through the shared mapper
    # (a 504 answering only-if-cached is cache_miss), and a 3xx too, 304
    # included (an executor with a cache answers its own revalidation as the
    # stored 200), except the download's hop-1 redirect, which comes back as
    # the response.
    def executor_reply(reply, url, request, download:)
      if !(reply.respond_to?(:status) && reply.respond_to?(:headers) && reply.respond_to?(:body))
        [ nil, Basecamp::UsageError.new("executor must return a Basecamp::ExecutorResponse, got #{reply.class}") ]
      elsif !(reply.status.is_a?(Integer) && reply.status.between?(200, 599))
        # A final response: an informational 1xx, 0 or anything past 599 is
        # no status the SDK can map, and must not read as a success or a 5xx.
        [ nil, Basecamp::UsageError.new("executor returned status #{reply.status.inspect}; " \
          "a final HTTP status from 200 to 599 is expected") ]
      elsif !(reply.headers.nil? || reply.headers.is_a?(Hash))
        [ nil, Basecamp::UsageError.new("executor returned headers as a #{reply.headers.class}; a Hash is expected") ]
      elsif reply.status >= 400
        headers = Faraday::Utils::Headers.new.update(reply.headers || {})
        cache_only = Http.only_if_cached?(request.header("Cache-Control"))
        [ nil, map_status(reply.status, reply.body.to_s, headers, refresh_on_401: false, cache_only: cache_only) ]
      elsif reply.status.between?(300, 399) && !download
        headers = Faraday::Utils::Headers.new.update(reply.headers || {})
        from = reply_url(reply) || request.url
        [ nil, status_3xx_error(reply.status, reply.body.to_s, headers, from) ]
      else
        headers = Faraday::Utils::Headers.new.update(reply.headers || {})
        final_url = reply_url(reply)
        [ Response.new(body: reply.body.to_s, status: reply.status, headers: headers,
          embedded_people: Http.embedded_people_url?(final_url || url), url: final_url), nil ]
      end
    end

    # Whether an executor's reply is a revalidation the hooks report as
    # from_cache (SPEC §13 "Revalidated responses"): its not_modified, read
    # only on a GET answered 2xx. A 304 it hands back is api_error, flag or
    # not, and has no response here.
    def revalidated?(request, response, reply)
      request.method == "GET" && !response.nil? && response.status.between?(200, 299) && \
        ExecutorResponse.not_modified?(reply)
    end

    # Where an executor's reply says it came from: nil when it reports no URL
    # or a blank one (any duck-typed reply, not only an ExecutorResponse).
    def reply_url(reply)
      reply.respond_to?(:url) ? ExecutorResponse.url_or_nil(reply.url) : nil
    end

    # The absolute URL Faraday would send for url and params: the same query
    # encoding (and order) the default stack puts on the wire.
    def executor_url(url, params)
      request = @faraday.build_request(:get) do |req|
        req.url(url)
        req.params.update(params) if params&.any?
      end
      @faraday.build_exclusive_url(request.path, request.params, request.options.params_encoder).to_s
    end

    # The error DefaultExecutor raises for a request: a keyed create's, as
    # the default stack surfaces it (SPEC §13 "The key on an ambiguous
    # failure"), with the key the request carries.
    def default_executor_error(error, request)
      key = request.header("Idempotency-Key")
      keyed = request.method.to_s.casecmp?("POST") && keyed_operation?(:post, request.operation_id) && !key.nil?
      keyed ? keyed_error(error, key) : error
    end

    # A create the client marked idempotent because it was built while the
    # origin honours Idempotency-Key: a POST of a generated operation not
    # declared idempotent, carrying a key, that may be retried. A POST
    # declared idempotent, and every PUT and DELETE, stays single-attempt.
    def retrying_create?(request)
      body = request.body
      request.method.to_s.casecmp?("POST") && request.idempotent && \
        keyed_operation?(:post, request.operation_id) && !request.header("Idempotency-Key").nil? && \
        executor_retry_policy(request).max_attempts > 1 && \
        (body.nil? || (body.is_a?(RequestBody) && (body.bytes? || body.rereadable?)))
    end

    # The policy the default executor applies to an executor request: its own,
    # or, for one built by hand without one, the operation's declared policy
    # (SPEC §13). A request outside any operation keeps the error taxonomy.
    def executor_retry_policy(request)
      request.retry_policy || \
        (request.operation_id && RetryPolicy.for(request.operation_id, method: request.method.to_s.upcase,
          idempotent: request.idempotent, cap: @config.max_retries, base_delay: @config.base_delay))
    end

    # body: a keyed create's (SPEC §13 "Idempotency Keys"), sent on every
    # attempt; JSON unless raw_content_type names a raw body's type. call: the
    # call's state from {#begin_call}, whose headers ride every attempt and
    # which every response settles; a keyed call's attempts are judged by
    # {#keyed_retry?}. key: the Idempotency-Key the request carries, whose 409
    # in progress is retried; defaults to the call's (DefaultExecutor passes
    # the one its request carries, built retry-eligible).
    def request_with_retry(method, url, params: {}, body: nil, raw_content_type: nil, allow_cross_origin: false,
      operation: nil, retry_on: nil, accept: "application/json", download: false, request_options: nil,
      base_headers: nil, policy: nil, call: nil, key: call&.key)
      op_retry = operation && Http.operation_retry(operation)
      # The cap is floored at one attempt on every path: whether a request
      # reaches the wire at all must not depend on whether the operation
      # carries a declared retry block (#532). A declared operation ceiling
      # still clamps the floored cap downward.
      caller_cap = [ @config.max_retries, 1 ].max
      max_attempts = op_retry ? [ caller_cap, op_retry.fetch("maxAttempts") ].min : caller_cap
      if policy
        # An executor request's own policy (SPEC §13), which the SDK filled
        # under this cap and a wrapper may have narrowed.
        max_attempts = [ max_attempts, [ policy.max_attempts, 1 ].max ].min
        retry_on = policy.retry_on
      end
      attempt = 0
      refreshed_once = false
      last_error = nil

      loop do
        attempt += 1
        break if attempt > max_attempts

        # Each rescue only CLASSIFIES the attempt; the retry side effects run
        # below, outside every handler. An exception raised inside a rescue
        # clause bypasses that begin's sibling rescues, so refreshing there
        # would let a NetworkError from the token endpoint escape the loop
        # with budget still on the table.
        error = nil
        stale_auth = nil

        begin
          # retry_count: 1 leaves the 401 replay to this loop, as
          # refresh_replay: false does for single_request.
          return single_request_raw(method, url, body: body, content_type: raw_content_type, attempt: attempt, \
            request_options: request_options, base_headers: base_headers, retry_count: 1, call: call) \
            if raw_content_type || body.is_a?(RequestBody)

          return single_request(method, url, params: params, body: body, attempt: attempt,
            allow_cross_origin: allow_cross_origin, accept: accept, refresh_replay: false, download: download,
            request_options: request_options, base_headers: base_headers, call: call)
        rescue Basecamp::AuthError => e
          # SPEC §4: the refresh replay is a request on the wire, so it spends
          # an attempt from THIS budget rather than an uncounted one inside
          # single_request. max_retries is a total attempt count (#461), and a
          # cap of one means one request whatever would have caused the second.
          #
          # The budget is checked BEFORE refresh so a rotation is never burned
          # on an attempt the loop has no room to make.
          #
          # A keyed create's replay is the mutation path's: one, uncounted,
          # whatever the budget, as it was before keyed creates ran this loop.
          raise e if refreshed_once || e.http_status != 401 || (attempt >= max_attempts && call&.key.nil?)

          stale_auth = e
        rescue Basecamp::RateLimitError, Basecamp::NetworkError, Basecamp::ApiError => e
          error = e
        end

        if stale_auth
          # SPEC §4 tracks refresh with an "attempted" boolean, not a
          # "succeeded" one, so mark it BEFORE invoking the provider: a refresh
          # that raises still counts as the one attempt this request gets.
          # Otherwise a transient token-endpoint failure lets the NEXT 401 in
          # the same request call refresh again — and if the first call reached
          # the server and rotated the token before its response was lost, the
          # second spends a refresh token that is already dead.
          refreshed_once = true

          begin
            refreshed = @token_provider&.refreshable? && @token_provider.refresh
          rescue Basecamp::RateLimitError, Basecamp::NetworkError, Basecamp::ApiError => e
            # A token endpoint that times out is a transient failure of this
            # attempt, not a terminal auth fault: it retries under the same
            # budget, exactly as it did when the replay lived in single_request.
            error = e
          else
            raise stale_auth unless refreshed

            # No backoff: the token is fresh, and the server never asked us to
            # wait. The replay still costs the attempt counted above, except
            # a keyed create's, which reuses its attempt's number.
            attempt -= 1 if call&.key
            next
          end
        end

        if error
          eligible = if call&.key.nil?
            retry_eligible?(error, op_retry, retry_on) || in_progress?(error, key)
          elsif stale_auth.nil?
            # The create's own failure, not its token refresh's: probe once
            # when it is ambiguous and support unknown, then judge it by
            # what the client knows now.
            probe_support(call, url) if probe?(call, error, resendable: attempt < max_attempts)
            keyed_retry?(error, call.key, op_retry, retry_on)
          else
            false
          end
          raise error unless eligible

          last_error = error

          # Don't sleep if this was the last attempt
          break if attempt >= max_attempts

          delay = calculate_delay(attempt, error.retry_after, policy)

          hook_url = download ? Security.display_url(url) : url
          @hooks.on_retry(RequestInfo.new(method: method.to_s.upcase, url: hook_url, attempt: attempt),
                          attempt + 1, error, delay)
          sleep(delay)
        end
      end

      noun = max_attempts == 1 ? "attempt" : "attempts"
      raise last_error || Basecamp::ApiError.new("Request failed after #{max_attempts} #{noun}")
    end

    # SPEC §7 Gate 2 for a keyed create, read at each retry decision: it is
    # retry-eligible while the origin honours keys, and then retries its
    # declared statuses, a network error, and a 409 in progress.
    def keyed_retry?(error, key, op_retry, retry_on)
      @idempotency.honoured? && \
        (error.is_a?(Basecamp::NetworkError) || in_progress?(error, key) || retry_eligible?(error, op_retry, retry_on))
    end

    # SPEC §13 "Probe on ambiguity": a keyed create whose response is lost (a
    # network error once the request may have been sent), while support is
    # unknown, on a client with no app executor, probes once per call — and
    # only when the call could still resend (resendable: attempts left under
    # the cap; an honoured origin resends every network error). A status is
    # an answer, never ambiguous: an honoured create retries only its retry
    # block's statuses, so a 5xx sends no probe. A
    # one-shot body never reaches here (it isn't retried), the client has no
    # whole-call deadline, and a cancellation (Timeout.timeout, Thread#raise)
    # unwinds past this as no StandardError, so each surfaces at once.
    def probe?(call, error, resendable:)
      resendable && !call.probed && !call.probe && @executor.nil? && !@idempotency_probe.nil? && @idempotency.unknown? && \
        error.is_a?(Basecamp::NetworkError) && !error.instance_variable_get(:@unsent)
    end

    # Sends the probe: one GetMyProfile on the create's account, through the
    # generated method and this stack, carrying no Fresh-After and none of
    # the call's request options or key. Only what its response says about
    # support counts; its body, status and any failure are discarded.
    def probe_support(call, url)
      call.probed = true
      account = account_of(url)
      begin
        Idempotency.probing { @idempotency_probe.call(account) } if account
      rescue StandardError
        nil
      end
    end

    # The account a request addresses: the first path segment after the
    # API origin's own path, when it is a number.
    def account_of(url)
      base = URI.parse(@config.base_url).path.chomp("/")
      path = URI.parse(url).path
      segment = path.start_with?("#{base}/") ? path.delete_prefix("#{base}/").split("/").first : nil
      segment if segment&.match?(/\A\d+\z/)
    rescue URI::Error
      nil
    end

    # Runs one call, and settles what a keyed create's failure means (SPEC
    # §13 "Refusals", "The key on an ambiguous failure"): a 400
    # idempotency_unsupported refusing the key the SDK minted is sent once
    # more without it (resendable: the body can be sent again), a new
    # request that is never retried; an outcome-unknown refusal is
    # {OutcomeUnknownError}; any other error keeps its type and gains the
    # key, and a network error is not retryable. Yields the call to send.
    #
    # The key an error carries is the one the call's last request went out
    # with (Call#sent): a refusal before attempt 1 went out carries none, and
    # one on a retry or the keyless resend carries the key sent before it.
    def with_idempotency_key(call, resendable: true)
      response, error = begin
        [ yield(call), nil ]
      rescue Basecamp::Error => e
        raise if call.key.nil? || call.sent.nil?

        [ nil, e ]
      end

      if error.nil?
        # A keyed create's answer that fails to decode is one the create may
        # be behind: its error carries the key ({Response#json}). The keyless
        # resend's answer, below, carries none.
        response.idempotency_key = call.sent if call.key && call.sent
        response
      elsif resendable && unsupported_refusal?(error, call)
        resend = call.keyless
        begin
          yield resend
        rescue Basecamp::Error => e
          e.instance_variable_set(:@idempotency_key, resend.sent) if e.idempotency_key.nil?
          raise
        end
      else
        raise keyed_error(error, call.sent)
      end
    end

    # Whether a keyed create's error is the refusal of the key the SDK
    # minted: a 400 idempotency_unsupported. A caller's key fails as any 400.
    def unsupported_refusal?(error, call)
      call.minted && error.http_status == 400 && \
        error.instance_variable_get(:@body_code) == Idempotency::UNSUPPORTED
    end

    # A keyed create's error as the caller sees it: an outcome-unknown
    # refusal as {OutcomeUnknownError}, anything else as itself with the key.
    def keyed_error(error, key)
      code = error.instance_variable_get(:@body_code)
      outcome_unknown = \
        (error.http_status == 409 && [ Idempotency::OUTCOME_UNKNOWN, Idempotency::UNREPLAYABLE ].include?(code)) || \
        (error.http_status == 410 && code == Idempotency::KEY_EXPIRED)
      if outcome_unknown
        OutcomeUnknownError.new(error.message, idempotency_key: key, http_status: error.http_status, \
          hint: error.hint, request_id: error.request_id, retry_after: error.retry_after).tap do |unknown|
          unknown.instance_variable_set(:@executor_response, error.instance_variable_get(:@executor_response))
        end
      else
        error.instance_variable_set(:@idempotency_key, key) if error.idempotency_key.nil?
        # A create's lost response is not safe to resend blind: only under
        # this key, to a server that honours it, which the caller judges.
        error.instance_variable_set(:@retryable, false) if error.is_a?(Basecamp::NetworkError)
        error
      end
    end

    # For a governed request — an operation's declared retry block, or an
    # explicit declared set such as the download flow's — a status-bearing
    # error retries exactly when the declared retryOn set says so: the error
    # taxonomy's retryable flag neither widens the set (500 is retryable in
    # errors.rb but not declared) nor vetoes it. Status-less errors (network
    # failures) and all ungoverned traffic keep the taxonomy's judgment.
    def retry_eligible?(error, op_retry, retry_on)
      # A cache-only miss is never retried, whatever a declared set says: the
      # request asked not to reach the origin (SPEC §6 step 10).
      return false if error.code == ErrorCode::CACHE_MISS

      declared = retry_on || op_retry&.fetch("retryOn")
      if declared && error.http_status
        declared.include?(error.http_status)
      else
        error.retryable?
      end
    end

    # Memoized per-operation retry metadata, keyed by canonical operation ID.
    # Benign-race memoization: concurrent first loads compute identical values.
    def self.operation_retry(operation)
      operation_metadata(operation)&.dig("retry")
    end

    # An operation's generated metadata (retry block, idempotent trait), or nil.
    def self.operation_metadata(operation)
      # UTF-8 regardless of process locale — JSON is UTF-8 (RFC 8259), and
      # LC_ALL=C would otherwise read as US-ASCII.
      @operation_metadata ||= JSON.parse(
        File.read(File.join(__dir__, "generated", "metadata.json"), encoding: "UTF-8")
      ).fetch("operations").freeze
      operation && @operation_metadata[operation]
    end

    # call: the call's state ({#begin_call}): its headers go after the SDK's
    # own and before the caller's, and the response settles into it (SPEC §13
    # "Read-Your-Writes Tokens", "Idempotency Keys"). Under DefaultExecutor
    # there is none: the request's headers are already complete, and the
    # client above the executor settles what it returns.
    def single_request(method, url, params:, body:, attempt:, retry_count: 0, allow_cross_origin: false,
      accept: "application/json", refresh_replay: true, download: false, request_options: nil, base_headers: nil,
      call: nil)
      pair = RequestPair.new(@hooks)
      assert_credential_origin!(url, allow_cross_origin)
      # download: the SPEC §9 projection for a URL whose query can carry a
      # credential (download hop 1) — hooks see origin+path, and a transport
      # error is severed below; the wire request keeps url.
      info = RequestInfo.new(method: method.to_s.upcase, url: download ? Security.display_url(url) : url,
                             attempt: attempt)
      pair.start(info)

      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      failure = nil
      result = begin
        headers = base_headers ? authenticated(base_headers) : request_headers(accept: accept, json_body: !body.nil?)
        headers.merge!(call_headers(call)) if call && base_headers.nil?
        response = @faraday.run_request(method, url, body, headers) do |req|
          req.params.merge!(params) if params.any?
          apply_request_options(req, request_options, merge_headers: base_headers.nil?)
          call&.prepared(req.headers)
        end

        settle(call, response.headers, response.status)
        duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time
        redirect = api_redirect(response, url, download: download)
        result = RequestResult.new(status_code: response.status, duration: duration, error: redirect)
        pair.on_request_end(info, result)
        raise redirect if redirect

        Response.new(
          body: response.body,
          status: response.status,
          headers: response.headers,
          embedded_people: Http.embedded_people_url?(url),
          url: response.env&.url&.to_s
        )
      rescue Faraday::Error => e
        # Only kept: see faraday_failure.
        failure = e
      rescue Basecamp::UsageError => e
        refused(e, info: info, hooks: pair, start_time: start_time)
      end

      if failure.nil?
        result
      else
        settle_failure(call, failure)
        error = faraday_failure(failure, info: info, hooks: pair, start_time: start_time, download: download,
          refresh_on_401: refresh_replay)
        # 401 replay for callers that come here directly (mutations), which
        # have no retry loop to own it. request_with_retry passes
        # refresh_replay: false and replays from the loop so the extra request
        # draws from the attempt budget (SPEC §4).
        if refresh_replay && retry_count < 1 && replay_after_refresh?(error)
          single_request(method, url, params: params, body: body, attempt: attempt, retry_count: retry_count + 1,
            allow_cross_origin: allow_cross_origin, accept: accept, refresh_replay: refresh_replay, download: download,
            request_options: request_options, base_headers: base_headers, call: call)
        else
          raise error, cause: error.cause
        end
      end
    rescue Exception => e # rubocop:disable Lint/RescueException -- ends the request, then re-raised
      pair&.abandon(e)
      raise
    end

    # A request refused before it was sent (configure moved its origin, or
    # changed its method or Idempotency-Key): it started, so the hooks see it
    # end, with the refusal.
    def refused(error, info:, hooks:, start_time:)
      duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time
      hooks.on_request_end(info, RequestResult.new(status_code: nil, duration: duration, error: error))
      raise error
    end

    # The Faraday error a request ended in, as the SDK error the caller raises,
    # with the request's end reported to the hooks: a status error through the
    # shared mapper, anything else as a transport failure.
    #
    # Called after the rescue that caught the Faraday error, never inside it,
    # and the caller raises with cause: error.cause. A Faraday error holds the
    # request it failed on, Authorization header and body included, and
    # anything raised inside that rescue would take it as Ruby's own cause:
    # the mapped error, a token provider's error from the refresh a 401 runs,
    # anything the replay after that refresh raises.
    def faraday_failure(exception, info:, hooks:, start_time:, download: false, refresh_on_401: true)
      # Faraday::TimeoutError < Faraday::ServerError: named first, or a
      # stalled read classifies as a status-less api_error.
      if exception.is_a?(Faraday::TimeoutError) || \
          !(exception.is_a?(Faraday::ServerError) || exception.is_a?(Faraday::ClientError))
        transport_failure(exception, info: info, hooks: hooks, start_time: start_time, download: download)
      else
        duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time
        error = handle_error(exception, refresh_on_401: refresh_on_401)
        hooks.on_request_end(info, RequestResult.new(
          status_code: exception.response&.dig(:status),
          duration: duration,
          error: error,
          retry_after: error.respond_to?(:retry_after) ? error.retry_after : nil
        ))
        error
      end
    end

    # Whether a 401 the status mapper just refreshed for is sent again, once,
    # with the refreshed token (SPEC §4); spends the refresh when it is.
    def replay_after_refresh?(error)
      replay = error.is_a?(Basecamp::AuthError) && error.http_status == 401 && @token_refreshed
      @token_refreshed = false if replay
      replay
    end

    # A transport failure — no HTTP response, so no status to map — as the
    # network error the caller and on_request_end both see: a timeout by name,
    # anything else as a connection failure, both retryable (SPEC §6). Its
    # cause is the Faraday error's scrubbed stand-in ({Error.scrubbed_cause}).
    # download: on hop 1 the Faraday error can render the URL it failed on, so
    # it is neither the cause nor the hint (SPEC §9).
    def transport_failure(exception, info:, hooks:, start_time:, download: false)
      duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time
      error = if download
        Basecamp::NetworkError.new
      else
        Basecamp::NetworkError.new(transport_failure_message(exception), cause: exception)
      end
      # Read here, where the Faraday error still wraps the adapter's: a
      # request that never left fails unambiguously (SPEC §13 "Probe on
      # ambiguity"). The scrubbed cause keeps no wrapped exception.
      error.instance_variable_set(:@unsent, Idempotency.unsent?(exception))
      hooks.on_request_end(info, RequestResult.new(duration: duration, error: error))
      error
    end

    def transport_failure_message(exception)
      exception.is_a?(Faraday::TimeoutError) ? "Request timed out" : "Connection failed"
    end

    # accept: nil is the binary-download carve-out (SPEC §14): hop 1 sends
    # Authorization and User-Agent only, because it is not a JSON API call.
    # Every other caller keeps the JSON Accept.
    #
    # json_body: a JSON request body's Content-Type is named here rather than
    # left to Faraday's :json middleware, which would add the same value later,
    # inside the stack — so a request_options configure hook, which runs before
    # the stack, sees every header the SDK owns. The wire is unchanged.
    def request_headers(accept: "application/json", json_body: false)
      headers = { "User-Agent" => USER_AGENT }
      headers["Accept"] = accept if accept
      headers["Content-Type"] = "application/json" if json_body
      authenticate(headers)
    end

    # SPEC §13 order, on every attempt and page: the SDK has built the request
    # (owned headers included), then the caller's headers are set — replacing a
    # same-named header the SDK did not own; Faraday's header map compares
    # names case-insensitively — then the options ride into the Faraday request
    # context, where the caller's adapter or middleware reads them, then the
    # configure hook runs. A fresh context hash, never a mutation of the
    # existing one: Faraday copies the connection's request options shallowly,
    # so an in-place merge would leak one call's options into the next.
    # Nil or empty options leave the request exactly as it was.
    #
    # merge_headers: false under DefaultExecutor, whose request's headers are
    # already the complete set (the options' included, as the app may have
    # changed them): merging the options again would undo the app's change.
    def apply_request_options(req, request_options, merge_headers: true)
      unless request_options.nil? || request_options.empty?
        req.headers.merge!(request_options.headers) if merge_headers
        req.options.context = (req.options.context || {}).merge(RequestOptions::CONTEXT_KEY => request_options)
        configure_within_origin(req, request_options.configure) if request_options.configure
      end
    end

    # configure may change anything on the request but where it goes: the
    # origin it resolves to against the connection's url_prefix (req.path may
    # be relative to it) is taken before and after, and a move — or a path
    # that no longer resolves — is refused before the request enters the
    # stack, so nothing is sent.
    #
    # The method is fixed too: retry eligibility and the cache were decided for
    # it, and a GET's retries applied to a write would repeat it when a response
    # is lost.
    #
    # And the Idempotency-Key is the SDK's (SPEC §13 "Idempotency Keys"): its
    # presence and value are taken before and after, and a hook that adds,
    # removes or changes it is refused the same way, on every attempt, replay
    # and resend. So every request this stack sends carries the key the call
    # set, and nothing downstream asks which key an attempt sent. Faraday's
    # header map compares names case-insensitively, and the SDK's middleware
    # sets no key, so what is read here is what goes.
    def configure_within_origin(req, configure)
      before = request_origin(req)
      method = req.http_method
      key = idempotency_key_of(req)
      configure.call(req)
      after = request_origin(req)
      raise Basecamp::UsageError.new("request_options configure changed the request origin", \
        hint: "configure may change anything on the request except its scheme, host and port, its method " \
          "and its Idempotency-Key.") \
        if after.nil? || after != before
      raise Basecamp::UsageError.new("request_options configure may not change the request's method") \
        unless req.http_method == method
      raise Basecamp::UsageError.new("request_options configure may not add, remove or change the Idempotency-Key", \
        hint: "pass your own key as the Idempotency-Key request option header, which every attempt carries.") \
        unless idempotency_key_of(req) == key
    end

    # A request's Idempotency-Key as [present, value]: absent is a value too.
    # The value is a copy, so a hook that rewrites the header's String in
    # place (String#replace) cannot change the snapshot along with it.
    def idempotency_key_of(req)
      [ req.headers.key?("Idempotency-Key"), req.headers["Idempotency-Key"]&.dup ]
    end

    def request_origin(req)
      uri = @faraday.build_exclusive_url(req.path)
      uri.host.nil? ? nil : [ uri.scheme&.downcase, uri.host.downcase, uri.port ]
    rescue URI::Error, ArgumentError, TypeError
      nil
    end

    # call: as {#single_request}'s.
    def single_request_raw(method, url, body:, content_type:, attempt:, request_options: nil, base_headers: nil,
      retry_count: 0, call: nil)
      pair = RequestPair.new(@hooks)
      assert_credential_origin!(url, false)
      # Coerced once, so the replay after a refreshed 401 reopens the same body
      # (an IO seeks back to where it stood) rather than coercing a spent one.
      body = RequestBody.coerce(body) unless body.is_a?(String)
      info = RequestInfo.new(method: method.to_s.upcase, url: url, attempt: attempt)
      pair.start(info)

      start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      stream = nil
      failure = nil

      result = begin
        headers = base_headers ? authenticated(base_headers) : request_headers.merge("Content-Type" => content_type)
        headers.merge!(call_headers(call)) if call && base_headers.nil?
        payload = body
        # An IO is framed as a stream too: handed to Net::HTTP bare, it has
        # neither Content-Length nor chunked framing and is refused.
        payload, stream = streamed_payload(body, headers) if body.is_a?(RequestBody)
        response = @faraday.run_request(method, url, payload, headers) do |req|
          apply_request_options(req, request_options, merge_headers: base_headers.nil?)
          call&.prepared(req.headers)
        end

        settle(call, response.headers, response.status)
        duration = Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time
        redirect = api_redirect(response, url, download: false)
        result = RequestResult.new(status_code: response.status, duration: duration, error: redirect)
        pair.on_request_end(info, result)
        raise redirect if redirect

        Response.new(
          body: response.body,
          status: response.status,
          headers: response.headers,
          embedded_people: Http.embedded_people_url?(url)
        )
      rescue Faraday::Error => e
        # Only kept: see faraday_failure.
        failure = e
      rescue Basecamp::UsageError => e
        refused(e, info: info, hooks: pair, start_time: start_time)
      ensure
        # A stream factory may hand back anything that reads; close it when it can.
        stream.close if stream.respond_to?(:close)
      end

      if failure.nil?
        result
      else
        # Only the first send refreshes: a 401 on the replay is raised as it
        # is, since no second replay follows to use another token. Nor does a
        # body that can be opened once (a pipe): there is no replay to use the
        # token on, so its 401 is raised as answered, not as a usage error
        # from reopening it (SPEC section 18).
        replayable = retry_count < 1 && (!body.is_a?(RequestBody) || body.rereadable?)
        settle_failure(call, failure)
        error = faraday_failure(failure, info: info, hooks: pair, start_time: start_time,
          refresh_on_401: replayable)
        # SPEC §4: the token handle_error just refreshed is used, once, as
        # single_request's mutation path does; refreshing and then raising
        # would spend a rotation for nothing.
        if replayable && replay_after_refresh?(error)
          single_request_raw(method, url, body: body, content_type: content_type, attempt: attempt,
            request_options: request_options, base_headers: base_headers, retry_count: retry_count + 1, call: call)
        else
          raise error, cause: error.cause
        end
      end
    rescue Exception => e # rubocop:disable Lint/RescueException -- ends the request, then re-raised
      pair&.abandon(e)
      raise
    end

    # A RequestBody as Faraday's payload for one attempt: bytes as a String
    # (unless progress is wanted), anything else as a freshly opened stream,
    # which Net::HTTP sends as body_stream. Net::HTTP refuses a body_stream
    # with neither Content-Length nor chunked framing, so the SDK sets one:
    # these are the transport's own framing headers, never a caller's.
    # Returns [payload, stream-to-close-or-nil].
    def streamed_payload(body, headers)
      return [ body.data, nil ] if body.bytes? && body.on_progress.nil?

      io = body.open
      reader = body.on_progress ? RequestBody::ProgressReader.new(io, total: body.length, on_progress: body.on_progress) : io
      if body.length
        headers["Content-Length"] = body.length.to_s
      else
        headers["Transfer-Encoding"] = "chunked"
      end
      [ reader, body.close_after_send? ? io : nil ]
    end

    # SPEC §13 "Request Executor" refuses nothing here, but these two
    # endpoints are credentialed cross-origin reads (Launchpad, a discovered
    # issuer), not API-origin requests: an app executor authenticates the API
    # origin, and the SDK holds no credential to send them with.
    def refuse_credentialed_absolute_under_executor!
      raise Basecamp::UsageError.new("the authorization document is not available on a client built with an executor", \
        hint: "Fetch it with the app's own runtime, or use a client built with a token provider.") if @executor
    end

    # base_headers (DefaultExecutor) already carry the SDK's descriptive
    # headers and the caller's; only Authorization is added, per attempt.
    def authenticated(base_headers)
      authenticate(base_headers.dup)
    end

    # Runs the auth strategy on a request's headers. Net::HTTP refuses a header
    # value carrying CR or LF with an ArgumentError that quotes the whole value,
    # and a credential is exactly what a strategy sets, so a value the strategy
    # added or changed that the request options would refuse (CR, LF or NUL) is
    # refused here first, as an auth error that names no value, keeps no cause
    # and has no status: nothing was sent, so there is no 401 to refresh on
    # (SPEC §12, "The secrets are a closed set").
    def authenticate(headers)
      # Each value copied too: a strategy may append to a value in place.
      before = headers.transform_values(&:dup)
      @auth_strategy.authenticate(headers)
      if headers.any? { |name, value| before[name] != value && value.to_s.b.match?(RequestOptions::UNSAFE_VALUE) }
        raise Basecamp::AuthError.new("auth strategy set a header that is not a valid header value", \
          hint: "Check the access token or session value for a stray line break", http_status: nil)
      end
      headers
    end

    # refresh_on_401: false leaves the token alone — the caller (request_with_retry)
    # owns the refresh so it can gate it on the attempt budget before spending a
    # rotation. Classifying an error should not rotate credentials as a side effect.
    def handle_error(error, refresh_on_401: true)
      status = error.response&.dig(:status)
      body = error.response&.dig(:body)
      headers = error.response&.dig(:headers) || {}
      request_headers = error.response&.dig(:request, :headers) || {}
      cache_only = Http.only_if_cached?(request_headers["Cache-Control"] || request_headers["cache-control"])

      err = map_status(status, body, headers, refresh_on_401: refresh_on_401, cache_only: cache_only)
      # Kept for DefaultExecutor, which hands the final response back as a
      # response rather than an error. Status, headers and body only: the
      # Faraday error's request carries Authorization.
      err.instance_variable_set(:@executor_response, ExecutorResponse.new(status: status || 0, headers: headers, \
        body: body.to_s))
      err
    end

    # SPEC §13 "Redirect Handling", §6: the stack never follows a redirect of
    # an API request, so a cross-origin one carries no credential anywhere; a
    # 3xx is surfaced as its mapped error, never handed to a decoder as if it
    # were the answer. A 304 too: the SDK keeps no cache and sends no
    # validator of its own, so a 304 answers nothing it holds (§13
    # statuses-pass-through: api_error). Only download hop 1 returns its 3xx,
    # to the download flow that follows it (§14). Carries the response for
    # DefaultExecutor, which hands every status back.
    def api_redirect(response, url, download:)
      status = response.status
      if !download && status.between?(300, 399)
        err = status_3xx_error(status, response.body.to_s, response.headers, url)
        err.instance_variable_set(:@executor_response, ExecutorResponse.new(status: status, \
          headers: response.headers, body: response.body.to_s))
        err
      end
    end

    # A 3xx answering an API request as its SPEC §6 error. A redirect's message
    # names the Location's origin only, never the whole Location, whose path
    # or query may be signed (§13 "Redirect Handling"); a 304 maps as any
    # other status.
    def status_3xx_error(status, body, headers, url)
      if status == 304
        map_status(status, body, headers, refresh_on_401: false)
      else
        origin = Http.location_origin(headers["Location"], url)
        target = origin ? " to #{origin}" : ""
        retry_after = parse_retry_after(headers["Retry-After"])
        err = Basecamp::ApiError.from_status(status, "Redirect (HTTP #{status})#{target} not followed",
          retry_after: retry_after)
        request_id = headers["X-Request-Id"]
        err.instance_variable_set(:@request_id, request_id) if request_id
        err
      end
    end

    # A Location's origin (scheme://host, and the port when not the scheme's
    # default), resolved against the request URL when relative; nil when
    # absent or unparsable. Nothing of its path, query or userinfo.
    # @api private
    def self.location_origin(location, url)
      if location.is_a?(String) && !location.strip.empty?
        uri = url ? URI.join(url.to_s, location.strip) : URI.parse(location.strip)
        port = uri.port == uri.default_port ? "" : ":#{uri.port}"
        uri.scheme && uri.host && !uri.host.empty? ? "#{uri.scheme.downcase}://#{uri.host.downcase}#{port}" : nil
      end
    rescue URI::Error, ArgumentError
      nil
    end

    # Whether a Cache-Control value carries the only-if-cached directive. Read
    # as bytes: a header value need not be valid UTF-8.
    # @api private
    def self.only_if_cached?(value)
      value.is_a?(String) && value.b.split(",").any? { |directive| directive.strip.casecmp?("only-if-cached") }
    end

    # Whether a request is cache-only (SPEC §13 "Cache Policy and Reactive
    # Reads"): a GET or HEAD (+read+) whose Cache-Control carries
    # only-if-cached. A write carrying the header still goes to the origin,
    # so it is never cache-only. The one predicate for attach, capture,
    # support and require, on the default stack and the app executor's.
    # @api private
    def self.cache_only?(read, cache_control)
      read && only_if_cached?(cache_control)
    end

    # The shared status mapper (SPEC §6) behind both executors.
    # cache_only: the request carried Cache-Control: only-if-cached, so a 504
    # is the cache's "nothing stored", not a gateway failure.
    def map_status(status, body, headers, refresh_on_401: true, cache_only: false)
      retry_after = parse_retry_after(headers["Retry-After"] || headers["retry-after"])
      request_id = headers["X-Request-Id"] || headers["x-request-id"]
      # SPEC §6 step 3: a body's error_description becomes the hint. Class
      # defaults (AuthError, ForbiddenError) still apply when the body has none.
      hint = Basecamp.parse_error_hint(body)

      err = case status
      when 401
        # Try token refresh; flag for caller to retry
        @token_refreshed = refresh_on_401 && @token_provider&.refreshable? && @token_provider.refresh
        Basecamp::AuthError.new("Authentication failed", hint: hint)
      when 403
        Basecamp::ForbiddenError.new("Access denied", hint: hint)
      when 404
        message = Security.truncate(Basecamp.parse_error_message(body) || "Not found")
        Basecamp::NotFoundError.new(message: message, hint: hint)
      when 429
        Basecamp::RateLimitError.new(retry_after: retry_after, hint: hint)
      when 400, 422
        field_errors = Basecamp.parse_field_errors(body)
        message = Security.truncate(
          Basecamp.compose_validation_message(Basecamp.parse_error_message(body), field_errors) || "Validation failed"
        )
        people = status == 422 ? Basecamp.parse_template_library_confirmation_people(body) : nil
        if people
          Basecamp::PeopleConfirmationRequiredError.new(
            message, people: people, hint: hint, http_status: status, field_errors: field_errors
          )
        else
          Basecamp::ValidationError.new(message, hint: hint, http_status: status, field_errors: field_errors)
        end
      when 409
        Basecamp.conflict_error_from(body, Basecamp.parse_error_message(body), hint: hint, retry_after: retry_after)
      when 507
        # A 5xx status carrying a client fact: the account is out of storage, or
        # at its webhook ceiling. Retrying cannot satisfy it, so this is decided
        # before the 5xx arms below.
        message = Security.truncate(Basecamp.parse_error_message(body) || "Account limit reached")
        Basecamp::LimitExceededError.new(message, hint: hint)
      when 500
        Basecamp::ApiError.new("Server error (500)", http_status: 500, retryable: true, hint: hint, retry_after: retry_after)
      when ->(code) { code == 504 && cache_only }
        # RFC 9111 §5.2.1.7: the cache's answer to only-if-cached when nothing
        # is stored. Decided before the gateway arm, and never retried.
        Basecamp::CacheMissError.new(http_status: 504)
      when 502, 503, 504
        # retry_after rides along here as it does on the 429 arm (SPEC §6
        # "HTTP Status Mapping Algorithm"): request_with_retry reads the delay
        # off the error, so this is also what makes a 503's Retry-After govern
        # the sleep rather than the backoff curve.
        Basecamp::ApiError.new(
          "Gateway error (#{status})", http_status: status, retryable: true, hint: hint, retry_after: retry_after
        )
      else
        message = Security.truncate(Basecamp.parse_error_message(body) || "Request failed (HTTP #{status})")
        Basecamp::ApiError.from_status(status || 0, message, hint: hint, retry_after: retry_after)
      end

      err.instance_variable_set(:@request_id, request_id) if request_id
      # The body's top-level code, which a keyed create's refusals are read
      # by (SPEC §13 "Refusals").
      err.instance_variable_set(:@body_code, Idempotency.error_code(body))
      # Every status carries a parsed Retry-After (SPEC §6), including the arms
      # whose error classes take no such argument.
      err.instance_variable_set(:@retry_after, retry_after) if retry_after && err.retry_after.nil?
      err
    end

    def build_url(path, allow_cross_origin: false)
      # Schemes are case-insensitive (RFC 3986): detect absolute URLs on a
      # lowercased copy so HTTPS://... is not mis-joined onto the base URL.
      lower_path = path.downcase
      if lower_path.start_with?("https://")
        return path if allow_cross_origin
        return path if Security.localhost?(path) || Security.same_origin?(path, @config.base_url)

        raise Basecamp::UsageError.new("URL origin does not match configured base URL: #{Security.truncate(path)}")
      elsif lower_path.start_with?("http://")
        # Localhost may use plain HTTP for local development, as may a listed
        # development host — but only on the base URL's origin: the listed
        # hosts are exempt from HTTPS, never from the same-origin rule that
        # localhost waives. Every other host must use HTTPS.
        development_host = Security.development_host?(path, @config.development_http_hosts)
        return path if Security.localhost?(path) || (development_host && Security.same_origin?(path, @config.base_url))

        reason = development_host ? "URL origin does not match configured base URL" : "URL must use HTTPS"
        raise Basecamp::UsageError.new("#{reason}: #{Security.truncate(path)}")
      end

      path = "/#{path}" unless path.start_with?("/")
      "#{@config.base_url}#{path}"
    end

    # Attach-point backstop: refuse to attach credentials to a foreign origin
    # before the auth strategy adds the bearer token. Localhost is carved out
    # for dev/test. allow_cross_origin is granted only by get_absolute (for the
    # trusted Launchpad authorization endpoint) or get_authorization_document (for
    # a URL constructed against an issuer that internal discovery selected and
    # validated); every other absolute URL must be same-origin with the base URL.
    def assert_credential_origin!(url, allow_cross_origin)
      return if allow_cross_origin
      return if Security.localhost?(url) || Security.same_origin?(url, @config.base_url)

      raise Basecamp::UsageError.new(
        "Refusing to send credentials to a different origin than base URL: #{Security.truncate(url)}"
      )
    end

    def calculate_delay(attempt, server_retry_after, policy = nil)
      # Retry-After is server-directed and exempt from the ceiling (SPEC §7);
      # only the locally-computed term saturates.
      return server_retry_after if server_retry_after&.positive?

      # Exponential backoff: min(base_delay * 2^(attempt-1), ceiling) + jitter,
      # or an executor request's own delay and curve (SPEC §13).
      base = policy ? policy_backoff(policy, attempt) : Config.saturating_backoff(@config.base_delay, attempt)
      jitter = rand * @config.max_jitter
      base + jitter
    end

    def policy_backoff(policy, attempt)
      seconds = [ policy.base_delay_ms, 0 ].max / 1000.0
      case policy.backoff
      when "constant" then [ seconds, Config::MAX_BACKOFF_DELAY ].min
      when "linear" then [ seconds * attempt, Config::MAX_BACKOFF_DELAY ].min
      else seconds.positive? ? Config.saturating_backoff(seconds, attempt) : 0.0
      end
    end

    # SPEC §6 MAX_RETRY_AFTER_SECONDS: the value a parsed Retry-After saturates
    # at, in both wire forms. A representability bound pinned once for all six
    # SDKs (the narrowest retry_after integer any of them ships, and the ceiling
    # §16 already names), not a policy cap. Ruby's Integer is arbitrary-
    # precision, so without it the failure was one layer down: sleep raised
    # RangeError on the retry path.
    MAX_RETRY_AFTER_SECONDS = 2_147_483_647

    def parse_retry_after(value, now: Time.now)
      return nil if value.nil? || value.empty?

      # RFC 9110 spells delay-seconds as 1*DIGIT: no sign, which Integer()
      # would accept. A value over the ceiling saturates whatever its width,
      # since 1*DIGIT has no upper bound and no digit string is malformed for
      # its length.
      if value.match?(/\A\d+\z/)
        # Bounded before conversion, which is what the reference does here too
        # — its own comment says "the width test comes before ParseInt so no
        # conversion can overflow". So this is a contract divergence rather
        # than a hardening choice: the gate existed there and not here, and the
        # comment above fixed the consequence (sleep raising on a bignum)
        # rather than the conversion that produced it.
        seconds = Ids.bounded_decimal(value, signed: false)
        return MAX_RETRY_AFTER_SECONDS if seconds == :overflow
        return nil unless seconds.is_a?(Integer) && seconds.positive?

        return [ seconds, MAX_RETRY_AFTER_SECONDS ].min
      end

      # Try parsing as HTTP-date. Rounded UP (SPEC §6 step 2): truncating a
      # sub-second remainder toward zero turned a date 400ms out into 0, which
      # reads as "no usable value" and drops onto the backoff curve, and
      # retried up to a second before the moment the server named.
      begin
        date = Time.httpdate(value)
        diff = (date - now).ceil
        return [ diff, MAX_RETRY_AFTER_SECONDS ].min if diff.positive?
      rescue ArgumentError
        # Not a valid HTTP-date
      end

      nil
    end

    # Returns the contents of the first non-empty <...> pair.
    #
    # This is the leftmost-match semantics of /<([^>]+)>/ without the regex.
    # CodeQL flags that pattern as polynomial-redos (alert 48): every "<" is
    # retried as a start position, and each scan runs to the end of the string.
    # Onigmo does not actually realize the blowup — measured linear to 3.2M
    # characters — so this is a consistency and correctness change here rather
    # than a remediation. Searching for ">" from *after* the "<" is linear by
    # construction, and it is what the other five SDKs now do.
    #
    # The scan runs over a binary view, and that is the whole point in Ruby.
    # Neither of the obvious spellings is both fast and total:
    #
    #   String#index(str, offset) takes a CHARACTER offset, and on a string
    #   whose coderange is not CR_7BIT Ruby walks from the start to convert it —
    #   O(cursor) per call. The skip loop below advances the cursor once per
    #   empty <>, so character indexing is quadratic on any header carrying a
    #   non-ASCII byte — seconds, against 5ms for the regex it replaces, on the
    #   input measured below.
    #
    #   String#byteindex(str, offset) is O(1), but it RAISES IndexError when the
    #   offset does not land on a character boundary — and on malformed UTF-8 it
    #   does. In "\xC2<\x80>" the "\xC2" is a two-byte lead, so byte 2, the
    #   offset just past the "<", is mid-character by Ruby's reckoning and
    #   byteindex(">", 2) blows up. The header is attacker-influenced, so that
    #   is a reachable crash, not a curiosity.
    #
    # ASCII-8BIT has no multi-byte characters and therefore no boundaries to
    # violate: every offset into part.b is O(1) AND legal, whatever the bytes
    # say. force_encoding hands the caller's encoding back on the way out, so
    # UTF-8 in gives UTF-8 out and binary in gives binary out. Measured on
    # "é" + "<>" * n: 2.7ms / 8.2ms / 31.7ms at n = 10k / 40k / 160k, against
    # 64.7ms / 988.1ms / 15,459.7ms for the character version — still linear.
    # Parity with the character version is exact: 0 mismatches and 0 raises over
    # 400,000 random byte strings drawn from <, >, a, /, \xC2, \x80, \xFF, \xC3,
    # \xA9 and force-encoded to UTF-8. It has to be, because "<" and ">" are
    # ASCII and UTF-8 is self-synchronising, so neither can match inside a
    # multi-byte sequence.
    #
    # The other five SDKs index by byte (Go), UTF-16 code unit
    # (TypeScript/Kotlin), flat code point (Python) or an O(1) native
    # String.Index (Swift) — all already linear; only Ruby had to ask for it.
    #
    # An empty <> is skipped rather than returned, because [^>]+ requires at
    # least one character: the regex would move on to the next "<", and so does
    # this.
    def extract_angle_bracketed(part)
      bytes = part.b
      result = nil
      cursor = 0

      while cursor && result.nil?
        start = bytes.index("<", cursor)
        finish = start && bytes.index(">", start + 1)

        if finish.nil?
          cursor = nil
        elsif finish > start + 1
          result = bytes[(start + 1)...finish]
        else
          cursor = start + 1
        end
      end

      result && result.force_encoding(part.encoding)
    end

    def parse_next_link(link_header)
      # A non-ASCII-compatible tag (UTF-16/32; only a stub or custom adapter
      # produces one — Faraday's Net::HTTP adapter always yields ASCII-8BIT)
      # defeats the byte scan below: "<" is 3C 00 in UTF-16LE, so the ASCII
      # literals never match and a genuinely UTF-16LE header parsed to nil
      # silently, where the pre-#678 character path at least crashed loudly.
      # Transcoding to UTF-8 up front restores parsing for that case, and
      # rebinding the local means the retag at the bottom hands back UTF-8.
      #
      # ASCII bytes MIStagged UTF-16LE split by bytesize parity, and both
      # outcomes are deliberate:
      #   - odd (the natural case): invalid UTF-16LE, encode raises, and the
      #     fallthrough keeps today's refusal — the scan extracts the URL
      #     still mistagged, and Security.same_origin? refuses the follow
      #     (ApiError), so no origin-check bypass opens up.
      #   - even: valid UTF-16LE by construction, transcodes to CJK mojibake
      #     with no rel="next", parses to nil (was: the ApiError above).
      #     Garbage-tagged garbage; nil is as good a refusal as a raise.
      unless link_header.nil? || link_header.encoding.ascii_compatible?
        begin
          link_header = link_header.encode(Encoding::UTF_8)
        rescue Encoding::UndefinedConversionError, Encoding::InvalidByteSequenceError,
               Encoding::ConverterNotFoundError
          # Not decodable under its claimed encoding — scan the raw bytes.
        end
      end

      next_url = nil

      unless link_header.nil? || link_header.empty?
        # Split a binary view for the same reason extract_angle_bracketed scans
        # one: String#split and String#strip raise ArgumentError on a broken
        # coderange, so a header carrying malformed UTF-8 crashed here, one
        # frame above the extractor — fixing only the extractor would leave the
        # header just as fatal. ASCII-8BIT has no invalid sequences, so the
        # split is total, and strip and include? behave identically against the
        # ASCII-only literals used below. The extracted URL is retagged with the
        # caller's encoding so the .b round trip is invisible to well-formed
        # input.
        link_header.b.split(",").each do |part|
          part = part.strip
          next_url = extract_angle_bracketed(part) if part.include?('rel="next"')
          break unless next_url.nil?
        end

        next_url = next_url&.force_encoding(link_header.encoding)
      end

      next_url
    end
  end

  # Wraps an HTTP response.
  class Response
    # @return [String] response body
    attr_reader :body

    # @return [Integer] HTTP status code
    attr_reader :status

    # @return [Hash] response headers
    attr_reader :headers

    # Whether this response came from one of the reference's two positional
    # normalization surfaces. See +Http::EMBEDDED_PEOPLE_PATHS+.
    # @return [Boolean]
    attr_reader :embedded_people

    # The URL that answered: the request URL, or where the transport ended up
    # if it followed a redirect. Pagination resolves a relative Link against it
    # (SPEC §8). nil when the transport did not report one.
    # @return [String, nil]
    attr_reader :url

    # Gives JSON's own parse error the +idempotency_key+ reader every
    # Basecamp::Error has, for a keyed create's answer that is not JSON.
    # @api private
    module KeyedDecodeError
      attr_reader :idempotency_key
    end

    # The Idempotency-Key the keyed create this answers went out with: an
    # error decoding the body carries it ({#json}). nil on every other
    # response.
    # @api private
    attr_accessor :idempotency_key

    def initialize(body:, status:, headers:, embedded_people: false, url: nil)
      @body = body
      @status = status
      @headers = headers
      @embedded_people = embedded_people
      @url = url
    end

    # Parses the response body as JSON, normalizing Person-shaped objects.
    #
    # +operation+ is the channel the generated read path uses to name its
    # operation for the typed person-id decode ({PersonIdSites}). It is kept
    # apart from the +operation:+ a GET passes to {Http#get}, which selects the
    # declared retry policy: a mutation passes none there on purpose, and must
    # still have its response decoded.
    #
    # @param operation [String, nil] canonical operation id whose person-id
    #   sites to decode; nil decodes none
    # @param may_be_empty [Boolean] whether the operation may succeed with no
    #   body, which reads as nil
    # @return [Hash, Array, nil]
    # @raise [ApiError] when a person id at one of the operation's sites
    #   cannot be decoded
    # @raise [JSON::ParserError] when the body is not JSON
    def json(operation: nil, may_be_empty: false)
      unless may_be_empty && @body.to_s.empty?
        @json ||= begin
          Security.check_body_size!(@body, Security::MAX_RESPONSE_BODY_BYTES)
          result = JSON.parse(@body)
          Http.normalize_person_ids(result, embedded_people: @embedded_people)
          result
        end
        PersonIdSites.decode!(@json, operation)
      end
    rescue JSON::ParserError => e
      # JSON's error stays one, and on a keyed create's answer it gains a
      # reader for the key.
      raise @idempotency_key ? keyed(e.extend(KeyedDecodeError)) : e
    rescue Basecamp::Error => e
      raise keyed(e)
    end

    # Returns whether the response was successful (2xx).
    # @return [Boolean]
    def success?
      status >= 200 && status < 300
    end

    private

    # A decode error, with the key this answer's create sent (SPEC §13
    # "The key on an ambiguous failure"): the create may be behind it.
    def keyed(error)
      error.tap { error.instance_variable_set(:@idempotency_key, @idempotency_key) if error.idempotency_key.nil? }
    end
  end
end
