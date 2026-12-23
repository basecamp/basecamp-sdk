# frozen_string_literal: true

module Basecamp
  # Per-call request options (SPEC §13 "Per-Call Request Options"): what a
  # caller attaches to one call for the transport it brought, carried unread
  # to that transport on every request the call makes — each retry attempt,
  # the replay after a 401 token refresh, every page a walk fetches.
  #
  # - +values+ is opaque. The SDK never reads, copies into the request, logs or
  #   serializes it; key it by something the caller owns (a Symbol or an object
  #   it exported). The transport (Faraday middleware or an adapter the app
  #   installs through {Client#initialize}'s +faraday:+ seam) reads it from the
  #   Faraday request context:
  #   +env.request.context[Basecamp::RequestOptions::CONTEXT_KEY]+ is this
  #   object, so +.values+ is right there.
  # - +headers+ are extra request headers, sent on every request the call
  #   makes. A caller header replaces a same-named header the SDK does not own.
  #   The SDK's own headers (+Authorization+, +User-Agent+, +Accept+,
  #   +Content-Type+, compared case-insensitively) are refused, as is a name
  #   that is not an RFC 9110 token, two names that differ only by ASCII case
  #   (which one would win is the stack's choice, not the caller's), or a value
  #   carrying CR, LF or NUL: each is a {UsageError} raised here, at
  #   construction, so no request is ever sent.
  # - +configure+ is an optional callable receiving the +Faraday::Request+ on
  #   every attempt and page, after the SDK's own headers and the caller's, just
  #   before the request enters the middleware stack. It can change anything,
  #   owned headers included; that is the escape hatch the refusal is not. It
  #   cannot change the request's origin (scheme, host, port), its method, or
  #   its +Idempotency-Key+ (add, remove or change it): a configure that does
  #   is a {UsageError} and the request is not sent. On a retry, that ends the
  #   call with the {UsageError}; nothing more is sent.
  #
  # - +freshness+ is the read-your-writes mode (SPEC §13 "Read-Your-Writes
  #   Tokens"), the one option the SDK itself reads. +:automatic+ (the
  #   default) sends the client's live tokens on every read; +:require+ does
  #   too, and raises {NotConfirmedError} when a successful read is not
  #   answered +Freshness: fresh+; +:omit+ sends none. Any other value is
  #   +:automatic+. Only reads look at it.
  #
  # An +Idempotency-Key+ header is sent as given on a create, so a create
  # resent after a restart carries the key persisted with it (SPEC §13
  # "Idempotency Keys"), exactly as given: the SDK neither quotes nor
  # unquotes it, mints none for that call, and never resends it without
  # it. Only a value no header can carry as a key is a {UsageError}
  # here: an empty one, one over 257 characters, or one holding a character
  # outside 0x20-0x7E.
  #
  # Caller headers and +configure+ apply to API-origin requests only; the
  # download helpers take no request options.
  #
  # @example A cache policy chosen per call, read by the app's middleware
  #   CACHE_POLICY = Object.new.freeze  # a key the app owns
  #   opts = Basecamp::RequestOptions.new(values: { CACHE_POLICY => :cache_then_network })
  #   account.projects.list(request_options: opts)
  #   # ...and in a Faraday middleware installed with Client.new(faraday: ->(c) { c.use ... }):
  #   #   policy = env.request.context&.dig(Basecamp::RequestOptions::CONTEXT_KEY)&.values&.[](CACHE_POLICY)
  class RequestOptions
    # The Faraday request-context key the options ride under.
    CONTEXT_KEY = :basecamp_request_options

    # The SDK's own headers, lower-cased. A caller header naming one is refused.
    OWNED_HEADERS = %w[authorization user-agent accept content-type].freeze

    # SPEC §13 "Transport headers": framing and routing are the transport's. One
    # list in every SDK, whatever Faraday's adapter would let through: one that
    # sends it lets a caller reframe or reroute the request.
    TRANSPORT_HEADERS = %w[host content-length transfer-encoding connection keep-alive upgrade expect te trailer].freeze

    # RFC 9110 §5.6.2 token.
    TOKEN = /\A[!#$%&'*+\-.^_`|~0-9A-Za-z]+\z/

    # Characters a header value must not carry. Both patterns are matched
    # against a binary view, so a value or name in a broken encoding is judged
    # by its bytes rather than raising ArgumentError.
    UNSAFE_VALUE = /[\r\n\0]/

    # A caller Idempotency-Key a header can carry as a key, bare or quoted:
    # 1 to 257 characters from 0x20-0x7E (255 between a pair of quotes).
    IDEMPOTENCY_KEY = /\A[\x20-\x7E]{1,257}\z/

    # The freshness modes (SPEC §13 "Read-Your-Writes Tokens").
    FRESHNESS_MODES = %i[automatic require omit].freeze

    # @return [Hash] the caller's opaque values (a frozen copy), never read by the SDK
    attr_reader :values

    # @return [Hash{String => String}] extra request headers (frozen)
    attr_reader :headers

    # @return [#call, nil] hook receiving the Faraday::Request before each send
    attr_reader :configure

    # @return [Symbol] the read-your-writes mode: :automatic, :require or :omit
    attr_reader :freshness

    # @param values [Hash] opaque caller-keyed values for the transport
    # @param headers [Hash{String, Symbol => String}] extra request headers
    # @param configure [#call, nil] called with the Faraday::Request before each send
    # @param freshness [Symbol] :automatic (default), :require or :omit; any
    #   other value is :automatic
    # @raise [UsageError] on an owned header, a non-token name, two names
    #   differing only by case, a non-String value or one carrying CR, LF or
    #   NUL, an Idempotency-Key no header can carry, a non-Hash +values+,
    #   or a +configure+ that is not callable
    def initialize(values: {}, headers: {}, configure: nil, freshness: :automatic)
      raise UsageError.new("request_options values must be a Hash") unless values.is_a?(Hash)
      raise UsageError.new("request_options configure must respond to #call") \
        unless configure.nil? || configure.respond_to?(:call)

      # A frozen shallow copy: the caller's Hash changing later, or one call's
      # transport writing into EMPTY's, cannot reach another call. One already
      # frozen is kept as is, so options derived from others share it.
      @values = values.frozen? ? values : values.dup.freeze
      @headers = RequestOptions.validate_headers(headers)
      @configure = configure
      @freshness = FRESHNESS_MODES.include?(freshness) ? freshness : :automatic
    end

    # Whether these options change nothing about a request.
    # @return [Boolean]
    def empty?
      values.empty? && headers.empty? && configure.nil? && freshness == :automatic
    end

    # Whether a call made with +options+ may share the client's caches (the
    # Campfire index recordings summaries discover through, SPEC Appendix F):
    # no value, no +configure+, and no caller +Cache-Control+. An app executor
    # can route a call to another identity on a value, a configure can replace
    # the credential, and a Cache-Control changes what a cache beneath may
    # answer, so a read made under any of them is not every caller's to reuse.
    # Other headers share the cache. Only the values' count is read. Anything
    # but a RequestOptions or nil is refused first, as every call refuses it.
    # @api private
    # @param options [RequestOptions, nil]
    # @return [Boolean]
    def self.shares_client_caches?(options)
      check!(options).nil? || \
        (options.values.empty? && options.configure.nil? && options.headers.each_key.none? { |name| name.casecmp?("Cache-Control") })
    end

    # Refuses anything but a RequestOptions or nil, so a stray Hash is a usage
    # error at the call rather than a NoMethodError mid-request.
    # @api private
    # @param options [RequestOptions, nil]
    # @return [RequestOptions, nil]
    def self.check!(options)
      unless options.nil? || options.is_a?(RequestOptions)
        raise UsageError.new("request_options must be a Basecamp::RequestOptions, got #{options.class}")
      end

      options
    end

    # @api private
    def self.validate_headers(headers)
      raise UsageError.new("request_options headers must be a Hash") unless headers.is_a?(Hash)

      headers.each_with_object({}) do |(name, value), out|
        name = name.to_s
        # The token check comes first: it is ASCII-only, so the downcase below
        # never sees a string in a broken encoding.
        raise UsageError.new("request_options header name #{name.inspect} is not an HTTP token") \
          unless name.b.match?(TOKEN)
        if OWNED_HEADERS.include?(name.downcase)
          raise UsageError.new("request_options header #{name.inspect} is owned by the SDK", \
            hint: "Authorization, User-Agent, Accept and Content-Type are set by the SDK; " \
                  "use configure to change them deliberately.")
        end
        raise UsageError.new("request_options header #{name.inspect} is managed by the HTTP transport (framing or routing) and cannot be set per call") \
          if TRANSPORT_HEADERS.include?(name.downcase)
        # Faraday's header map folds case, so of two names differing only by
        # case one would silently replace the other.
        duplicate = out.each_key.find { |seen| seen.casecmp?(name) }
        raise UsageError.new("request_options headers #{duplicate.inspect} and #{name.inspect} " \
          "differ only by case") if duplicate
        raise UsageError.new("request_options header #{name} must have a String value") \
          unless value.is_a?(String)
        raise UsageError.new("request_options header #{name} value contains CR, LF or NUL") \
          if value.b.match?(UNSAFE_VALUE)
        if name.casecmp?("Idempotency-Key") && !value.b.match?(IDEMPOTENCY_KEY)
          raise UsageError.new("request_options Idempotency-Key must be 1 to 257 printable ASCII characters", \
            hint: "It is sent as given: use the key persisted with the pending record, " \
                  "with no control or non-ASCII characters.")
        end

        out[name] = value.dup.freeze
      end.freeze
    end

    # The options a call carries when it gave none.
    EMPTY = new.freeze
  end
end
