# frozen_string_literal: true

require "uri"

module Basecamp
  # SPEC.md section 24, "Link Validation": the check every generated link
  # sibling (+get_bookmark_by_link+, +complete_by_link+, ...) runs on its link
  # before any request and before the operation's hooks.
  #
  # It is the only gate on a link. {Http} carves localhost out of its
  # same-origin guards for development; a link gets no such carve-out, so a
  # link refused here is never sent.
  module LinkValidation
    # +<label>.basecampapi.com+, one DNS label, case-insensitive.
    API_HOST = /\A([a-z0-9](?:[a-z0-9-]*[a-z0-9])?)\.basecampapi\.com\z/i

    module_function

    # Validates +link+ for an operation that acts on +link_class+'s kind and
    # answers the URL to send.
    #
    # 1. The string as written may hold no space or control character (at or
    #    below U+0020, or U+007F, leading and trailing ones included: refused,
    #    never trimmed), no non-ASCII character, no backslash and no "%" that
    #    is not followed by two hex digits. It must then parse as an absolute
    #    URL (scheme and host) whose port, if written, is plain decimal digits,
    #    carrying no userinfo, query or fragment (an empty "@", "?" or "#"
    #    counts). Parsers disagree on each of these, so refusing them leaves
    #    the request target exactly the path as written.
    # 2. A link on the app origin of the configured base URL
    #    (+https://3.basecamp.com+ for +https://3.basecampapi.com+) is moved to
    #    the base URL's origin.
    # 3. The link must then be on the base URL's origin (scheme and host in any
    #    case, a default port written or not). The URL sent is always the base
    #    URL's origin as configured with the link's path as written.
    # 4. Its path, split on "/" as written (before percent-decoding), may hold
    #    no empty segment, no "." or ".." in any case or percent-encoding, and
    #    no encoded backslash (%5C, either case): a server could normalise
    #    those into another path after the account check passed.
    # 5. Its first path segment must be +account_id+.
    # 6. The segments after the account segment must end with the kind's path
    #    suffix. The last segment matches with or without one +.json+
    #    extension, judged after removing it; +*+ matches one segment that is
    #    neither empty nor +.json+ (for the last, once the extension is gone).
    #    An encoded slash (%2F, either case) is allowed only inside a +*+ that
    #    is the suffix's last segment (the Base64 sgid of +my/bookmarks/*+ and
    #    +my/unreads/*+, whose "/" Rails writes as %2F), and even there no
    #    part between encoded slashes may be empty, "." or "..".
    #
    # A refusal names the link's origin and path at most, never its
    # userinfo, query or fragment (SPEC.md section 9).
    #
    # @param link [LinkValue, String] a link value of +link_class+, or a String
    # @param link_class [Class] the kind's {LinkValue} subclass
    # @param base_url [String] the client's configured base URL
    # @param account_id [String, Integer] the account client's id
    # @return [String] the base URL's origin with the link's path as written
    # @raise [UsageError] when any step refuses the link
    def validate!(link, link_class:, base_url:, account_id:)
      raw = link_string(link, link_class)
      path = path_as_written(raw)
      url = on_base_origin(absolute!(raw), raw, path, base_url)
      path_segments = path.split("/", -1).drop(1)
      suffix_problem = path_segments.empty? ? nil : suffix_problem(path_segments.drop(1), link_class)

      if path_segments.empty? || path_segments.any? { |segment| unsafe_segment?(segment) }
        refuse(raw, "has an empty, dot or encoded-backslash path segment")
      elsif path_segments.first != account_id.to_s
        refuse(raw, "is not for account #{account_id} (its first path segment is #{path_segments.first.inspect})")
      elsif suffix_problem
        refuse(raw, suffix_problem)
      else
        url
      end
    end

    # SPEC.md section 24 +appOrigin+: the app origin Basecamp writes some
    # links on, derived from the API base URL, or nil when there is none.
    #
    # @param base_url [String]
    # @return [String, nil] e.g. "https://3.basecamp.com"
    def app_origin(base_url)
      label = begin
        URI.parse(base_url.to_s).host.to_s[API_HOST, 1]
      rescue URI::Error
        nil
      end
      label && "https://#{label.downcase}.basecamp.com"
    end

    # Step 4: a segment a server could resolve to some other path.
    def unsafe_segment?(segment)
      segment.empty? || segment.match?(/%5c/i) || dot_segment?(segment)
    end

    def dot_segment?(segment)
      %w[. ..].include?(segment.gsub(/%2e/i, "."))
    end

    # Step 6: why +segments+ (the path after the account segment) do not end
    # with the kind's path suffix, or nil when they do.
    def suffix_problem(segments, link_class)
      patterns = link_class.path_suffix.split("/")
      offset = segments.length - patterns.length
      mismatch = "is not a #{link_class.kind} link (its path does not end with #{link_class.path_suffix})"
      sgid = ->(index) { index - offset == patterns.length - 1 && patterns.last == "*" }

      if segments.each_with_index.any? { |segment, index| segment.match?(/%2f/i) && (index < offset || !sgid.(index)) }
        "has an encoded slash outside the sgid segment its kind's last * matches"
      elsif offset >= 0 && sgid.(segments.length - 1) && encoded_slash_parts_unsafe?(segments.last)
        "has an empty or dot part between encoded slashes"
      elsif offset.negative? || !patterns.each_with_index.all? { |pattern, index| pattern_matches?(pattern, segments[offset + index], last: index == patterns.length - 1) }
        mismatch
      end
    end

    # Inside an sgid, the parts between encoded slashes (of the segment as
    # written, and of its stem without one ".json") must be real: a hop that
    # decodes %2F would otherwise see an empty or dot segment.
    def encoded_slash_parts_unsafe?(segment)
      segment.match?(/%2f/i) &&
        [ segment, segment.delete_suffix(".json") ].any? do |candidate|
          candidate.split(/%2f/i, -1).any? { |part| part.empty? || dot_segment?(part) }
        end
    end

    # A literal pattern matches its segment exactly. A +*+ matches one segment
    # that is neither empty nor ".json" alone. The last segment is judged
    # with or without one ".json" extension.
    def pattern_matches?(pattern, segment, last:)
      candidates = last && segment.end_with?(".json") ? [ segment.delete_suffix(".json") ] : [ segment ]
      candidates << segment if last && pattern != "*"

      candidates.any? do |candidate|
        pattern == "*" ? !candidate.empty? && candidate != ".json" : pattern == candidate
      end
    end

    # The link's string. A link value of another kind is refused rather than
    # read: converting between kinds is explicit (+UnreadLink.new(link.to_s)+).
    def link_string(link, link_class)
      case link
      when link_class
        link.to_s
      when LinkValue
        raise UsageError.new("a #{link.class.name} was given where a #{link_class.name} is required; " \
          "convert it explicitly with #{link_class.name}.new(link.to_s)")
      when String
        link
      else
        raise UsageError.new("a #{link_class.kind} link must be a #{link_class.name} or a String, not #{link.class}")
      end
    end

    # Step 1: the parsed link, which must be absolute.
    def absolute!(raw)
      bytes = raw.b
      # Judged on the bytes as written, before any regex reads the string: a
      # non-ASCII or invalid UTF-8 byte is refused, not raised on.
      if bytes.match?(/[\x00-\x20\x7F-\xFF]/n)
        refuse(raw, "has a space, control or non-ASCII character")
      elsif bytes.include?("\\")
        refuse(raw, "has a backslash")
      elsif bytes.match?(/%(?![0-9A-Fa-f]{2})/)
        refuse(raw, "has a malformed percent escape")
      elsif bytes.match?(/[?#]/) || authority(bytes).include?("@")
        refuse(raw, "carries userinfo, a query or a fragment")
      else
        parsed!(raw, bytes)
      end
    end

    def parsed!(raw, bytes)
      uri = begin
        URI.parse(bytes)
      rescue URI::Error
        nil
      end
      port = authority(bytes)[/\A(?:\[[^\]]*\]|[^:]*):(.*)\z/m, 1]

      if port && !port.match?(/\A[0-9]+\z/)
        refuse(raw, "names a port that is not plain decimal digits")
      elsif !(uri && !uri.scheme.to_s.empty? && !uri.host.to_s.empty?)
        refuse(raw, "is not an absolute URL")
      elsif uri.userinfo || uri.query || uri.fragment
        refuse(raw, "carries userinfo, a query or a fragment")
      else
        uri
      end
    end

    # The authority as written: after "//", up to the path, query or fragment.
    def authority(raw)
      raw[%r{\A[^:/?#]+://([^/?#]*)}, 1].to_s
    end

    # The path as written: everything after the authority (step 1 refuses a
    # query or fragment before this is used to build a URL).
    def path_as_written(raw)
      raw.b[%r{\A[^:/?#]+://[^/?#]*([^?#]*)}, 1].to_s
    end

    # Steps 2 and 3: the URL to send, the base URL's origin as configured with
    # the link's path as written, whichever of the two origins it was on.
    def on_base_origin(uri, raw, path, base_url)
      origin = "#{uri.scheme}://#{uri.host}:#{uri.port}"
      app = app_origin(base_url)

      if (app && Security.same_origin?(origin, app)) || Security.same_origin?(origin, base_url)
        rebase(path, base_url)
      else
        refuse(raw, "is not on the configured base URL's origin")
      end
    end

    # +path+ on +base_url+'s origin.
    def rebase(path, base_url)
      base = URI.parse(base_url)
      port = base.port && base.port != base.default_port ? ":#{base.port}" : ""

      "#{base.scheme}://#{base.host}#{port}#{path}"
    end

    # Raises the usage error, naming the link by origin and path at most: no
    # userinfo, query or fragment (SPEC.md section 9), and no byte that is
    # not printable ASCII.
    def refuse(raw, reason)
      raise UsageError.new("Link #{Security.truncate(display(raw))} #{reason}")
    end

    # Everything up to the last "@" before the path goes, whether or not the
    # scheme has its "//": a WHATWG parser reads "https:u:p@host" as userinfo.
    def display(raw)
      shown = raw.b.split(/[?#]/n, 2).first.to_s
      parts = shown.match(%r{\A([^:/]*:[/\\]*)([^/]*)(.*)\z}mn)
      shown = "#{parts[1]}#{parts[2].split("@").last}#{parts[3]}" if parts&.[](2)&.include?("@")
      shown.gsub(/[^\x21-\x7E]/n) { |byte| format("%%%02X", byte.ord) }
    end
  end
end
