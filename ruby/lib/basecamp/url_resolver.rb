# frozen_string_literal: true

require "date"
require "set"

module Basecamp
  # URL resolution (SPEC.md §25): which modeled read does a Basecamp URL from
  # outside the program (a tapped deep link, a push target, an app_url)
  # address? Offline and never guessing: the paths it knows are the generated
  # {ResourceRoutes} table, and this module is only the matching algorithm. It
  # sends nothing, reads nothing and calls no hook.
  #
  # The URL is read as written: no URI parser repairs or decodes it, and
  # every check runs on its bytes, so a non-ASCII or invalid UTF-8 string is
  # +:invalid+ rather than an exception.
  #
  # @api private — {AccountClient#resolve_url} is the public surface.
  module UrlResolver
    # 2**53 - 1: the largest id every SDK's generated reads take without
    # rounding (SPEC.md §25 "Result").
    MAX_ID = (2**53) - 1

    DEFAULT_PORTS = { "https" => 443, "http" => 80 }.freeze

    # A byte step 1a refuses: at or below U+0020, U+007F, non-ASCII, or "\".
    FORBIDDEN_BYTE = /[\x00-\x20\x7F-\xFF\\]/n

    HOST_LABEL = /\A[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?\z/

    # Each route's paths, split into segment matchers once.
    COMPILED = ResourceRoutes::ROUTES.map do |route|
      types = route[:labels].to_h { |label| [ label[:name], [ label[:key], label[:type] ] ] }
      types["bucketId"] ||= [ :bucket_id, :integer ]
      label = lambda do |part|
        name = part[/\A\{(\w+)\}\z/, 1] or raise "ResourceRoutes: #{part.inspect} is not a label"
        types.fetch(name)
      end
      paths = route[:paths].map do |path|
        path.split("/").map do |part|
          if part.include?("@")
            left, _, right = part.partition("@")
            [ :pair, label.(left), label.(right) ]
          elsif part.start_with?("{")
            [ :label, label.(part) ]
          else
            [ :literal, part ]
          end
        end.freeze
      end
      { route: route, paths: paths.freeze }.freeze
    end.freeze

    module_function

    # @param url [String] the URL to resolve
    # @param base_url [String] the client's configured base URL
    # @param account_id [String] the account client's id
    # @param origins [Enumerable<String>, nil] further origins to accept
    # @param development_hosts [Array<String>, nil] hosts that may use plain http
    # @param web_origins [Array<String>] the client's configured web origins
    # @return [ResolvedUrl]
    # @raise [UsageError] for a malformed origin, before +url+ is read
    def resolve(url, base_url:, account_id:, origins: nil, development_hosts: nil, web_origins: [])
      accepted = accepted_origins(base_url, web_origins, development_hosts)
      each_origin(origins) { |origin| accepted << exact_origin!(origin, development_hosts) }
      resolve_raw(url, accepted, account_id.to_s)
    end

    # SPEC.md §25 acceptedOrigins: the base URL's origin, its origin family,
    # and the client's web origins. §24's links are checked against the same set.
    def accepted_origins(base_url, web_origins, development_hosts)
      accepted = web_origins.to_set { |origin| exact_origin!(origin, development_hosts) }
      base = base_origin(base_url)
      if base
        accepted << base
        ResourceRoutes::ORIGIN_FAMILIES.each do |family|
          members = family.map { |member| origin_of(member) }
          accepted.merge(members) if members.include?(base)
        end
      end
      accepted
    end

    # +origins+ one entry at a time, so the first bad one is refused before a
    # later one is even produced.
    def each_origin(origins, &)
      case origins
      when nil then nil
      when String then yield origins
      when Enumerable then origins.each_entry(&)
      else raise UsageError.new("resolver origins must be a String or an Enumerable of Strings")
      end
    end

    # The configured base URL's origin key, read as the client reads it
    # (URI.parse; the config has already validated it), or nil.
    # SPEC.md §25 "Which configuration it reads": the authority with any
    # userinfo dropped through the last "@", the host by step 1b as written,
    # and the port as a decimal number of any width. A step-1a byte in the
    # authority, a host outside the grammar or a port out of range gives no
    # origin. The path is not read.
    def base_origin(base_url)
      match = base_url.to_s.b.match(%r{\A(https?://)([^/?#]*)}i)
      authority = match && !match[2].match?(FORBIDDEN_BYTE) ? match[2].rpartition("@").last : nil
      host, colon, digits = authority&.partition(":")
      parts = \
        if authority.nil? || (!colon.empty? && !digits.match?(/\A[0-9]+\z/))
          nil
        else
          split_authority("#{match[1]}#{host}#{colon}#{digits.sub(/\A0+/, "")}".force_encoding(Encoding::UTF_8))
        end
      parts&.take(3)&.join(":")
    end

    # The origin key of one listed origin: a scheme and an authority with no
    # path, exact. +refused+ opens the usage error for any other.
    def exact_origin!(origin, development_hosts, refused: "resolver origin refused")
      key, reason = origin_key(origin, development_hosts)
      if reason
        raise UsageError.new("#{refused}: #{reason}")
      else
        key
      end
    end

    # The one rule for a listed origin, raising nothing: +[key, nil]+ for an
    # accepted origin, +[nil, reason]+ for a refused one. +development_hosts+
    # is taken as given (validated and lowercased); Config.web_origin_refusal
    # is the public face of this rule, and filters an app's list first.
    def origin_key(origin, development_hosts)
      ascii = String === origin && !origin.b.match?(FORBIDDEN_BYTE) ? origin.b.force_encoding(Encoding::UTF_8) : nil
      parts = ascii && split_authority(ascii)
      if !(String === origin)
        [ nil, "it is not a string" ]
      elsif parts.nil? || ![ "", "/" ].include?(parts[3])
        [ nil, "it is not a scheme and authority with no path" ]
      elsif parts[0] != "https" && !Security.permits_cleartext?(ascii, development_hosts)
        [ nil, "plain http is allowed only for localhost and development hosts" ]
      else
        [ parts.take(3).join(":"), nil ]
      end
    end

    # The origin key ("scheme:host:port", lowercased, port always written) of
    # a URL as written, or nil when step 1b would refuse it.
    def origin_of(url)
      parts = url.b.match?(FORBIDDEN_BYTE) ? nil : split_authority(url)
      parts&.take(3)&.join(":")
    end

    # Step 1b: the lowercased scheme and host, the port (the scheme's default
    # when none is written), and what follows the authority; nil when the
    # string does not begin with a scheme and a valid authority.
    def split_authority(raw)
      match = raw.match(%r{\A(https?)://([^/?#]*)(.*)\z}mi)
      host, colon, port = match ? match[2].partition(":") : []
      scheme = match && match[1].downcase

      if match.nil? || !valid_host?(host) || (!colon.empty? && !valid_port?(port))
        nil
      else
        [ scheme, host.downcase, colon.empty? ? DEFAULT_PORTS.fetch(scheme) : port.to_i, match[3] ]
      end
    end

    def valid_host?(host)
      !host.empty? && host.split(".", -1).all? { |label| label.match?(HOST_LABEL) }
    end

    def valid_port?(port)
      port.match?(/\A[0-9]{1,5}\z/) && port.to_i.between?(1, 65_535)
    end

    # Steps 1 to 8.
    def resolve_raw(url, accepted, account_id)
      raw = URI::Generic === url ? url.to_s : url
      bytes = String === raw ? raw.b : nil

      if bytes.nil? || bytes.match?(FORBIDDEN_BYTE)
        ResolvedUrl.new(outcome: :invalid)
      else
        # Only ASCII is left, so the bytes read the same in any encoding.
        resolve_ascii(bytes.force_encoding(Encoding::UTF_8), accepted, account_id)
      end
    end

    def resolve_ascii(raw, accepted, account_id)
      scheme, host, port, rest = split_authority(raw)
      path, _, fragment = rest.to_s.partition("#")
      path, _, query = path.partition("?")

      if scheme.nil? || path.match?(/%(?![0-9A-Fa-f]{2})/)
        ResolvedUrl.new(outcome: :invalid)
      elsif !accepted.include?([ scheme, host, port ].join(":"))
        ResolvedUrl.new(outcome: :foreign)
      elsif path.empty? || path == "/"
        ResolvedUrl.new(outcome: :unrecognized)
      else
        resolve_path(path.delete_suffix("/").split("/", -1).drop(1), fragment, !query.empty?, account_id)
      end
    end

    # Steps 3 (segments) to 8.
    def resolve_path(segments, fragment, queried, account_id)
      slug = segments.first
      account = slug.to_s.match?(/\A[0-9]{7,}\z/) ? slug.sub(/\A0+/, "") : ""

      if segments.any? { |segment| unsafe_segment?(segment) }
        ResolvedUrl.new(outcome: :invalid)
      elsif account.empty?
        ResolvedUrl.new(outcome: :unrecognized)
      elsif account != account_id.sub(/\A0+/, "")
        ResolvedUrl.new(outcome: :other_account, account_id: account.rjust(7, "0"))
      else
        match(segments.drop(1), fragment, queried, account.rjust(7, "0"))
      end
    end

    # Step 3: a segment that is empty, a dot segment in any case or
    # percent-encoding, or that holds an encoded slash or backslash.
    def unsafe_segment?(segment)
      segment.empty? || %w[. ..].include?(segment.gsub(/%2e/i, ".")) || segment.match?(/%2f|%5c/i)
    end

    # Steps 5 to 8.
    def match(segments, fragment, queried, account)
      json = segments.last&.end_with?(".json") || false
      segments = segments[0...-1] + [ segments.last.delete_suffix(".json") ] if json

      COMPILED.each do |compiled|
        compiled[:paths].each do |path|
          values = match_path(path, segments, json)
          return resource(compiled[:route], values, fragment, queried, account) if values
        end
      end
      ResolvedUrl.new(outcome: :unrecognized, account_id: account)
    end

    # Step 6 for one path: each label's value by keyword, or nil.
    def match_path(path, segments, json)
      if path.length != segments.length || (json && path.any? { |part| part.first == :pair })
        nil
      else
        values = {}
        matched = path.zip(segments).all? do |(type, a, b), segment|
          case type
          when :literal then a == segment
          when :label then bind(values, a, segment)
          else
            segment.count("@") == 1 && bind(values, a, segment.partition("@").first) &&
              bind(values, b, segment.partition("@").last)
          end
        end
        matched ? values : nil
      end
    end

    def bind(values, (key, type), segment)
      value = type == :date ? parse_date(segment) : parse_id(segment)
      values[key] = value unless value.nil?
      !value.nil?
    end

    # Steps 7 and 8.
    #
    # The query is never applied; +has_unapplied_query+ says one was there
    # where it may have filtered or paged the read (SPEC.md §25 "Unapplied
    # queries").
    def resource(route, values, fragment, queried, account)
      # A fragment directive (":~:text=…") is not part of the anchor;
      # browsers append it and strip it again.
      focus = fragment.partition(":~:").first
      anchor = focus.start_with?("__recording_") ? parse_id(focus.delete_prefix("__recording_")) : nil
      ref = ResourceRef.new(
        kind: route[:kind],
        operation: route[:operation],
        bucket_id: values[:bucket_id],
        params: route[:labels].to_h { |label| [ label[:key], values.fetch(label[:key]) ] },
        anchor: anchor,
        has_unapplied_query: queried && route[:query_filters]
      )
      ResolvedUrl.new(outcome: :resource, account_id: account, resource: ref)
    end

    # An integer label: ASCII digits, no leading zero, 1 to 2**53 - 1.
    def parse_id(segment)
      id = segment.match?(/\A[1-9][0-9]{0,15}\z/) ? segment.to_i : nil
      id if id && id <= MAX_ID
    end

    # The date label: YYYYMMDD or YYYY-MM-DD naming a real proleptic Gregorian
    # date, years 0001 to 9999, as "YYYY-MM-DD". Date's default calendar
    # switches to Julian before 1582-10-15, so the Gregorian one is named.
    def parse_date(segment)
      parts = segment.match(/\A([0-9]{4})([0-9]{2})([0-9]{2})\z/) || segment.match(/\A([0-9]{4})-([0-9]{2})-([0-9]{2})\z/)
      year, month, day = parts&.captures&.map(&:to_i)

      if parts && year >= 1 && Date.valid_date?(year, month, day, Date::GREGORIAN)
        format("%04d-%02d-%02d", year, month, day).freeze
      end
    end
  end
end
