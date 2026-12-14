# frozen_string_literal: true

require "json"

module Basecamp
  # Configuration for the Basecamp API client.
  #
  # @example Creating config with defaults
  #   config = Basecamp::Config.new
  #
  # @example Creating config with custom values
  #   config = Basecamp::Config.new(
  #     base_url: "https://3.basecampapi.com",
  #     timeout: 60,
  #     max_retries: 3
  #   )
  #
  # @example Loading config from environment
  #   config = Basecamp::Config.from_env
  class Config
    # @return [String] API base URL
    attr_accessor :base_url

    # @return [Integer] request timeout in seconds
    attr_accessor :timeout

    # @return [Integer] total request attempts for GET requests, including the
    #   initial request (0 sends no requests at all and raises)
    attr_accessor :max_retries

    # @return [Float] initial backoff delay in seconds
    attr_accessor :base_delay

    # @return [Float] maximum jitter to add to delays in seconds
    attr_accessor :max_jitter

    # @return [Integer] maximum pages to fetch in paginated requests
    attr_reader :max_pages

    # A validating writer, not attr_accessor: Http reads the config live at
    # every page boundary, so `config.max_pages = -1` after construction
    # replaced the validated cap with a value validate! would have refused —
    # the same second door TypeScript's compile-time-only `readonly` left
    # open. The config deliberately stays mutable (from_file → load_from_env
    # re-validation is builder-style by design); only the cap's invariant
    # must hold at assignment.
    #
    # @param value [Integer] maximum pages to fetch in paginated requests
    def max_pages=(value)
      validate_max_pages!(value)
      @max_pages = value
    end

    # Hosts that may use plain http, as localhost may (see #initialize).
    # Validated, lowercased and frozen at construction. Settable in code only:
    # never read from the environment or a config file.
    # @return [Array<String>]
    attr_reader :development_http_hosts

    # Web origins that are this client's Basecamp beyond the ones its base URL
    # implies (see #initialize). Validated and frozen at construction. Settable
    # in code only: never read from the environment or a config file.
    # @return [Array<String>]
    attr_reader :web_origins

    # One bare host name or IPv4 literal: dot-separated labels of letters,
    # digits, "_" and "-". No scheme, port, path, userinfo, wildcard or empty
    # label.
    DEVELOPMENT_HOST = /\A[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?(?:\.[a-z0-9_](?:[a-z0-9_-]*[a-z0-9_])?)*\z/i
    private_constant :DEVELOPMENT_HOST

    # Default values
    DEFAULT_BASE_URL = "https://3.basecampapi.com"
    DEFAULT_TIMEOUT = 30
    DEFAULT_MAX_RETRIES = 3
    DEFAULT_BASE_DELAY = 1.0
    DEFAULT_MAX_JITTER = 0.1
    DEFAULT_MAX_PAGES = 10_000

    # Ceiling on the backoff term (SPEC §7, "Backoff Ceiling"), in seconds.
    # Jitter is added after the clamp, so the longest single backoff sleep is
    # this plus +max_jitter+.
    MAX_BACKOFF_DELAY = 30.0

    # Smallest exponent +e+ with <tt>base_delay * 2**e >= MAX_BACKOFF_DELAY</tt>.
    #
    # Derived from the *configured* base rather than assumed. A fixed exponent
    # cap plus a trailing +min(..., MAX_BACKOFF_DELAY)+ looks equivalent and is
    # not: for a small enough base the capped product never reaches the ceiling,
    # so the delay plateaus below it forever. At +base_delay = 1e-30+ a cap of
    # 64 pins every attempt from 65 on at ~1.84e-11s — a tight retry loop, which
    # is the failure SPEC §7's ceiling exists to prevent, not an instance of it.
    #
    # Computed in the LOG domain rather than as
    # <tt>MAX_BACKOFF_DELAY / base_delay</tt>. That ratio coerces to
    # +Float::INFINITY+ for any base below ~1.67e-307, and falling back to a
    # fixed 1023 then saturates *early*: +base_delay = 1e-307+ reaches only
    # ~8.99s at exponent 1023, so returning the 30s ceiling there overstates the
    # specified term instead of tracking it. The log form has no such cliff, so
    # the numeric backstop is gone entirely rather than merely made rarer.
    #
    # @param base_delay [Float] initial backoff delay in seconds, strictly positive
    # @return [Integer] the exponent at which the term reaches the ceiling
    def self.saturating_exponent(base_delay)
      # log2 is correctly rounded but the subtraction is not, so the estimate can
      # land one either side of the true boundary. Both corrections are bounded
      # and evaluate the term with Math.ldexp, which scales directly and never
      # forms 2**e.
      exponent = [ (Math.log2(MAX_BACKOFF_DELAY) - Math.log2(base_delay)).ceil, 0 ].max
      exponent -= 1 while exponent > 0 && Math.ldexp(base_delay, exponent - 1) >= MAX_BACKOFF_DELAY
      exponent += 1 while Math.ldexp(base_delay, exponent) < MAX_BACKOFF_DELAY
      exponent
    end

    # Exponential backoff for a 1-based attempt, saturating at MAX_BACKOFF_DELAY.
    #
    # The clamp is load-bearing rather than defensive. Ruby's +**+ promotes
    # instead of overflowing, so +base_delay * (2**(attempt - 1))+ on a long
    # failure streak coerces to +Float::INFINITY+ — and +sleep(Float::INFINITY)+
    # never returns. A retry that never happens is not backoff.
    #
    # The exponent is compared against the point where the term reaches the
    # ceiling *before* the power is evaluated, so no intermediate leaves the
    # Float range and the term saturates AT the ceiling for every positive base
    # — the same contract Go, Kotlin and Swift get from comparing their
    # multiplier against <tt>MAX_BACKOFF_DELAY / base</tt> before multiplying.
    #
    # Below that point the term is scaled with +Math.ldexp+, which computes
    # <tt>base * 2**e</tt> directly. +2**e+ would be an unbounded Integer that
    # coerces to +Float::INFINITY+ long before the *product* leaves the Float
    # range, which is what forced the fixed cap this replaces.
    #
    # @param base_delay [Float] initial backoff delay in seconds
    # @param attempt [Integer] 1-based attempt number
    # @return [Float] the backoff term in seconds
    def self.saturating_backoff(base_delay, attempt)
      if base_delay <= 0
        0.0
      else
        exponent = [ attempt - 1, 0 ].max
        if exponent >= saturating_exponent(base_delay)
          MAX_BACKOFF_DELAY
        else
          [ Math.ldexp(base_delay, exponent), MAX_BACKOFF_DELAY ].min.to_f
        end
      end
    end

    # Creates a new configuration with the given options.
    #
    # @param base_url [String] API base URL
    # @param timeout [Integer] request timeout in seconds
    # @param max_retries [Integer] total request attempts for GET requests, including the initial request
    # @param base_delay [Float] initial backoff delay
    # @param max_jitter [Float] maximum jitter
    # @param max_pages [Integer] maximum pages to fetch
    # @param development_http_hosts [Enumerable<String>, nil] hosts that may
    #   use plain http, for a local server reached over a LAN name (say
    #   +3.basecamp.10.0.1.1.nip.io+ from an app on a physical device). Set it
    #   only in debug builds. Each entry is a bare host (no scheme, port, path,
    #   userinfo or wildcard), matched exactly and case-insensitively, on any
    #   port. It exempts those hosts from HTTPS only, never from the
    #   same-origin checks: credentials still go only to the base URL's
    #   origin. The platform analogues are Apple ATS NSExceptionDomains and
    #   Android network_security_config cleartextTrafficPermitted.
    # @param web_origins [Enumerable<String>, nil] web origins that are this
    #   client's Basecamp beyond the ones its base URL already implies: a
    #   staging, beta or local Basecamp's web app, say
    #   +https://app.staging.example.com+. Production needs none.
    #
    #   Basecamp writes some links (a message's +bookmark_url+) on its web
    #   origin, so the +_by_link+ methods refuse such a link until its origin
    #   is listed, and {AccountClient#resolve_url} reports it foreign. Listing
    #   an origin never sends it anything: a link's path goes to the base URL's
    #   origin, credential and all, whatever origin it came on. The list is
    #   there to catch a mistake, a link from another environment or another
    #   site, which would otherwise act on whatever has the same path here.
    #
    #   Each entry is a scheme and an authority with no path, matched exactly,
    #   port included: no wildcard, and no subdomain of a listed host. It is
    #   https, unless its host is localhost or in +development_http_hosts+.
    # @raise [UsageError] when an entry is not a bare host, or not an origin
    def initialize(
      base_url: DEFAULT_BASE_URL,
      timeout: DEFAULT_TIMEOUT,
      max_retries: DEFAULT_MAX_RETRIES,
      base_delay: DEFAULT_BASE_DELAY,
      max_jitter: DEFAULT_MAX_JITTER,
      max_pages: DEFAULT_MAX_PAGES,
      development_http_hosts: nil,
      web_origins: nil
    )
      @development_http_hosts = normalize_development_http_hosts(development_http_hosts)
      @web_origins = normalize_web_origins(web_origins)
      @base_url = normalize_url(base_url)
      @timeout = timeout
      @max_retries = max_retries
      @base_delay = base_delay
      @max_jitter = max_jitter
      @max_pages = max_pages

      require_secure_base_url!
      validate!
    end

    # Creates a Config from environment variables.
    #
    # Environment variables:
    # - BASECAMP_BASE_URL: API base URL
    # - BASECAMP_TIMEOUT: Request timeout in seconds
    # - BASECAMP_MAX_RETRIES: Total request attempts for GET requests, including the initial request
    #
    # @return [Config]
    def self.from_env
      new(
        base_url: ENV.fetch("BASECAMP_BASE_URL", DEFAULT_BASE_URL),
        timeout: ENV.fetch("BASECAMP_TIMEOUT", DEFAULT_TIMEOUT).to_i,
        max_retries: ENV.fetch("BASECAMP_MAX_RETRIES", DEFAULT_MAX_RETRIES).to_i
      )
    end

    # Loads configuration from a JSON file, with environment overrides.
    #
    # @param path [String] path to JSON config file
    # @return [Config]
    def self.from_file(path)
      # UTF-8 regardless of process locale — JSON is UTF-8 (RFC 8259), and
      # LC_ALL=C would otherwise read as US-ASCII.
      data = JSON.parse(File.read(path, encoding: "UTF-8"))
      config = new(
        base_url: data["base_url"] || DEFAULT_BASE_URL,
        timeout: data["timeout"] || DEFAULT_TIMEOUT,
        max_retries: data["max_retries"] || DEFAULT_MAX_RETRIES
      )
      config.load_from_env
      config
    rescue Errno::ENOENT
      from_env
    end

    # Loads environment variable overrides into this config.
    # @return [self]
    def load_from_env
      @base_url = normalize_url(ENV["BASECAMP_BASE_URL"]) if ENV["BASECAMP_BASE_URL"]
      @timeout = ENV["BASECAMP_TIMEOUT"].to_i if ENV["BASECAMP_TIMEOUT"]
      @max_retries = ENV["BASECAMP_MAX_RETRIES"].to_i if ENV["BASECAMP_MAX_RETRIES"]
      require_secure_base_url!
      validate!
      self
    end

    # Returns the default global config directory.
    # @return [String]
    def self.global_config_dir
      config_dir = ENV["XDG_CONFIG_HOME"] || File.join(Dir.home, ".config")
      File.join(config_dir, "basecamp")
    end

    # Why the configuration would refuse one entry: the entry as given and a
    # human-readable reason. Returned by {Config.development_http_host_refusal}
    # and {Config.web_origin_refusal}; nil from either means accepted.
    #
    # @!attribute [r] entry
    #   @return [Object] the entry exactly as given (usually a String)
    # @!attribute [r] reason
    #   @return [String] why it is refused, e.g. "carries a port; any port is
    #     allowed for a listed host"
    Refusal = Data.define(:entry, :reason) do
      # @return [String] +"<entry inspected>": <reason>+, the entry whole
      def to_s
        "#{Refusal.describe(entry)}: #{reason}"
      end

      # An entry inspected, without calling a method on it: a BasicObject
      # has none, and a refusal must not fail to describe what it refused.
      def self.describe(entry)
        Kernel === entry ? entry.inspect : Kernel.instance_method(:inspect).bind_call(entry)
      rescue StandardError
        "#<unprintable entry>"
      end
    end

    # Checks one +development_http_hosts+ entry (SPEC.md §9 "Development
    # Hosts") without raising. This is exactly the check {#initialize} applies
    # to each entry: the constructor raises UsageError when it returns a
    # refusal, so an app that builds the list at run time can filter its
    # candidates with it and never drift from the SDK's rule.
    #
    # An entry is a bare host name or IPv4 literal (no scheme, port, path,
    # userinfo or wildcard), in any case. Anything else, a non-String
    # included, is refused, never raised on.
    #
    # @param entry [Object] one candidate entry
    # @return [Refusal, nil] nil when the entry is accepted
    def self.development_http_host_refusal(entry)
      if development_http_host?(entry)
        nil
      else
        Refusal.new(entry: entry, reason: development_http_host_reason(entry))
      end
    end

    # Checks one +web_origins+ entry (SPEC.md §24 "Web Origins") without
    # raising. This is exactly the check {#initialize} applies to each entry:
    # the constructor raises UsageError when it returns a refusal.
    #
    # An origin is a scheme and an authority with no path, https unless its
    # host is localhost or a development host. +development_http_hosts+ is
    # the list the config would be built with, and may be the app's
    # unfiltered candidates: an entry counts only if
    # {Config.development_http_host_refusal} accepts it, compared
    # case-insensitively. So the answer is the one for the config the app
    # will build after filtering its hosts with that check.
    #
    # @param origin [Object] one candidate origin
    # @param development_http_hosts [Enumerable<String>, nil] candidate
    #   development hosts; nil or omitted is none
    # @return [Refusal, nil] nil when the origin is accepted
    # @raise [UsageError] when +development_http_hosts+ is a String or not
    #   Enumerable, as the constructor refuses it
    def self.web_origin_refusal(origin, development_http_hosts: [])
      _key, reason = Basecamp::UrlResolver.origin_key(origin, accepted_development_http_hosts(development_http_hosts))
      reason && Refusal.new(entry: origin, reason: reason)
    end

    def self.development_http_host?(entry)
      String === entry && entry.match?(DEVELOPMENT_HOST)
    rescue ArgumentError, EncodingError
      # Invalid bytes for the string's encoding, or an encoding the pattern
      # cannot read: not a host name.
      false
    end
    private_class_method :development_http_host?

    # Only explains a refusal development_http_host? has already decided; it
    # decides nothing, so a branch here can never admit or refuse an entry.
    def self.development_http_host_reason(entry)
      text = String === entry && entry.valid_encoding? && entry.encoding.ascii_compatible? ? entry : nil
      if !(String === entry)
        "is not a string"
      elsif !entry.valid_encoding?
        "is not valid #{entry.encoding} text"
      elsif text.nil?
        "is in #{entry.encoding}, which is not ASCII-compatible"
      elsif text.empty?
        "is empty"
      elsif text.match?(/[[:space:][:cntrl:]]/)
        "contains whitespace or a control character"
      elsif !text.ascii_only?
        "contains a non-ASCII character; write the host in ASCII (punycode)"
      elsif text.include?("://")
        "carries a scheme; give the bare host"
      elsif text.include?("@")
        "carries userinfo; give the bare host"
      elsif text.include?("/")
        "carries a path; give the bare host"
      elsif text.include?("*")
        "is a wildcard; each host is matched exactly"
      elsif text.include?("[") || text.count(":") > 1
        "is an IPv6 literal; only host names and IPv4 literals are allowed"
      elsif text.include?(":")
        "carries a port; any port is allowed for a listed host"
      else
        "is not a host name (dot-separated labels of letters, digits, hyphens and underscores, " \
          "none empty and none starting or ending with a hyphen)"
      end
    end
    private_class_method :development_http_host_reason

    # The development hosts web_origin_refusal checks against: the entries
    # development_http_host_refusal accepts, lowercased, as the constructor
    # would keep them.
    def self.accepted_development_http_hosts(hosts)
      if hosts.nil?
        []
      elsif hosts.is_a?(String) || !hosts.is_a?(Enumerable)
        raise Basecamp::UsageError.new("development_http_hosts must be a list of host names, not a #{hosts.class}")
      else
        hosts.filter_map { |entry| entry.downcase if development_http_host?(entry) }
      end
    end
    private_class_method :accepted_development_http_hosts

    private

    def validate!
      raise ArgumentError, "timeout must be positive" unless @timeout.is_a?(Numeric) && @timeout > 0
      raise ArgumentError, "max_retries must be non-negative" unless @max_retries.is_a?(Integer) && @max_retries >= 0
      validate_max_pages!(@max_pages)
    end

    # Shared by validate! and the max_pages= writer. Integer-only, so a
    # boolean or Float::INFINITY is refused along with zero and negatives.
    def validate_max_pages!(value)
      raise ArgumentError, "max_pages must be positive" unless value.is_a?(Integer) && value > 0
    end

    def normalize_url(url)
      url&.chomp("/")
    end

    # The base URL must be https, unless it is on localhost or a listed
    # development host. Run at construction and again when load_from_env
    # replaces the base URL; the hosts are the ones this config was built
    # with, never the environment's.
    def require_secure_base_url!
      unless Basecamp::Security.permits_cleartext?(@base_url, @development_http_hosts)
        Basecamp::Security.require_https!(@base_url, "base URL")
      end
    end

    def normalize_development_http_hosts(hosts)
      if hosts.nil?
        [].freeze
      elsif hosts.is_a?(String) || !hosts.is_a?(Enumerable)
        raise Basecamp::UsageError.new("development_http_hosts must be a list of host names, not a #{hosts.class}")
      else
        hosts.map { |entry| normalize_development_http_host(entry) }.uniq.freeze
      end
    end

    def normalize_web_origins(origins)
      if origins.nil?
        [].freeze
      elsif origins.is_a?(String) || !origins.is_a?(Enumerable)
        raise Basecamp::UsageError.new("web_origins must be a list of origins, not a #{origins.class}")
      else
        origins.map do |origin|
          refusal = self.class.web_origin_refusal(origin, development_http_hosts: @development_http_hosts)
          raise Basecamp::UsageError.new("web_origins entry refused: #{refusal.reason}") if refusal

          origin.dup.freeze
        end.freeze
      end
    end

    # Refused by exactly development_http_host_refusal, the public check.
    def normalize_development_http_host(entry)
      refusal = self.class.development_http_host_refusal(entry)
      if refusal
        raise Basecamp::UsageError.new(
          "development_http_hosts entry must be a bare host name (no scheme, port, path, userinfo or wildcard): " \
          "#{Basecamp::Security.truncate(Refusal.describe(entry))} #{refusal.reason}"
        )
      else
        entry.downcase.freeze
      end
    end
  end
end
