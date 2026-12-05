import Foundation

// MARK: - Server-Provided Links (SPEC §24)

/// A server-provided link of one kind: a URL Basecamp handed out for acting on
/// a resource (`bookmark_url`, `unread_url`, `completion_url`, ...).
///
/// Each kind is its own generated type (`BookmarkLink`, `UnreadLink`, ...), so
/// a link of one kind is not accepted where another is expected. Models keep
/// their `String` members and add a typed accessor (`recording.bookmarkLink`);
/// a persisted string is wrapped with the kind's initializer
/// (`BookmarkLink(saved)`). The service methods named `...ByLink` act on one.
public protocol BasecampLink: Hashable, Sendable, Codable, CustomStringConvertible {
    /// The kind's name in the spec's `LinkKind` enum, e.g. `"Bookmark"`.
    static var kind: String { get }
    /// The segments every link of this kind ends in, after the account id:
    /// `*` matches one non-empty segment, and the last segment may carry
    /// `.json`.
    static var pathSuffix: String { get }
    /// The link exactly as the server wrote it.
    var url: String { get }
    /// Wraps a link string. Nothing is checked until the link is acted on.
    init(_ url: String)
}

extension BasecampLink {
    public var description: String { url }
}

/// The one other origin Basecamp writes links on: the app host that pairs with
/// an API host `<label>.basecampapi.com` (SPEC §24 `appOrigin`). Nil for any
/// other base URL, localhost included.
func appOrigin(of baseURL: String) -> String? {
    guard let host = URL(string: baseURL)?.host?.lowercased() else { return nil }
    let apiSuffix = ".basecampapi.com"
    guard host.hasSuffix(apiSuffix) else { return nil }
    let label = host.dropLast(apiSuffix.count)
    guard !label.isEmpty, !label.contains(".") else { return nil }
    return "https://\(label).basecamp.com"
}

/// SPEC §24 "Link Validation": the URL a link of `kind` may be sent to from
/// a client for `accountId` on `baseURL`, or `.usage` naming why not.
///
/// The string is judged as written before any parser sees it: `URL(string:)`
/// on Darwin percent-encodes a space, tab or control character where Linux
/// Foundation refuses, so a character a parser would repair is refused here,
/// on both. The result is `baseURL`'s origin as configured followed by the
/// link's path as written, so the path checked is the path sent.
func validateLink(
    _ link: String, kind: String, pathSuffix: String, baseURL: String, accountId: String
) throws -> String {
    func refused(_ reason: String) -> BasecampError {
        let shown = redactedLink(link).map { ": \(BasecampError.truncate($0))" } ?? ""
        return .usage(
            message: "\(kind) link \(reason)\(shown)",
            hint: "Pass a \(kind) link this account's API returned, unchanged.")
    }

    // 1. The string as written: printable ASCII only, every "%" an escape.
    let scalars = Array(link.unicodeScalars)
    for (index, scalar) in scalars.enumerated() {
        if scalar.value <= 0x20 || scalar.value >= 0x7F {
            throw refused("has a space, control or non-ASCII character")
        }
        if scalar == "%" {
            let escape = scalars.dropFirst(index + 1).prefix(2)
            guard escape.count == 2, escape.allSatisfy(\.properties.isASCIIHexDigit) else {
                throw refused("has a % that is not a percent escape")
            }
        }
    }
    // A backslash anywhere: before the path some parsers read it as "/"; in
    // the path step 4 refuses it too.
    guard !link.contains("\\") else { throw refused("has a backslash") }
    guard let schemeEnd = link.range(of: "://") else { throw refused("is not an absolute URL") }
    let afterScheme = link[schemeEnd.upperBound...]
    let authority = afterScheme.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
    guard !authority.contains("@") else { throw refused("carries userinfo") }
    guard !link.contains("?") else { throw refused("carries a query") }
    guard !link.contains("#") else { throw refused("carries a fragment") }
    // A written port is plain decimal digits; ":+443" or an empty ":" never reaches a parser.
    let hostAndPort = authority.hasPrefix("[")
        ? authority[(authority.firstIndex(of: "]").map(authority.index(after:)) ?? authority.endIndex)...]
        : authority
    if let colon = hostAndPort.lastIndex(of: ":") {
        let port = hostAndPort[hostAndPort.index(after: colon)...]
        guard !port.isEmpty, port.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            throw refused("names a port that is not plain digits")
        }
    }
    guard let parsed = URL(string: link),
          let scheme = parsed.scheme, !scheme.isEmpty,
          let host = parsed.host, !host.isEmpty,
          parsed.user == nil, parsed.password == nil, parsed.query == nil, parsed.fragment == nil
    else { throw refused("is not an absolute URL") }
    let path = String(afterScheme.dropFirst(authority.count))

    // 2 and 3. On the configured origin, or on the app origin paired with it;
    //    either way the request goes to the configured origin as written there,
    //    with the link's path as written.
    let onAppOrigin = appOrigin(of: baseURL).map { isSameOrigin(link, $0) } ?? false
    guard onAppOrigin || isSameOrigin(link, baseURL) else {
        throw refused("is not on the configured API origin")
    }
    guard let baseSchemeEnd = baseURL.range(of: "://") else {
        throw refused("cannot be sent to the configured API origin")
    }
    let baseOrigin = String(baseURL[..<baseSchemeEnd.upperBound])
        + String(baseURL[baseSchemeEnd.upperBound...].prefix { $0 != "/" && $0 != "?" && $0 != "#" })

    // 4. Segments as written: none empty, none a dot segment in any spelling,
    //    no backslash, literal or encoded (%5C). An encoded slash (%2F) is
    //    judged in step 6, by where it sits.
    guard path.hasPrefix("/") else { throw refused("has no path") }
    let segments = path.dropFirst()
        .split(separator: "/", omittingEmptySubsequences: false)
        .map(String.init)
    for segment in segments {
        if segment.isEmpty { throw refused("has an empty path segment") }
        if isDotSegment(segment) { throw refused("has a dot segment") }
        if segment.lowercased().contains("%5c") { throw refused("has a backslash in a path segment") }
    }

    // 5. The client's own account (an encoded slash there fails this too).
    guard segments.first == accountId else {
        throw refused("is not for account \(accountId)")
    }

    // 6. The kind's path suffix, matched after the account segment only.
    let pattern = pathSuffix.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
    let afterAccount = segments.dropFirst()
    guard afterAccount.count >= pattern.count else {
        throw refused("does not end in /\(pathSuffix)")
    }
    let encodedSlash = "%2f"
    let misplacedSlash = "has an encoded slash outside an sgid"
    if afterAccount.dropLast(pattern.count).contains(where: { $0.lowercased().contains(encodedSlash) }) {
        throw refused(misplacedSlash)
    }
    for (index, (expected, segment)) in zip(pattern, afterAccount.suffix(pattern.count)).enumerated() {
        let isLast = index == pattern.count - 1
        // The last segment loses at most one ".json" before it is matched.
        let stem = isLast && segment.hasSuffix(".json") ? String(segment.dropLast(5)) : segment
        let lowered = stem.lowercased()
        if lowered.contains(encodedSlash) {
            // Only the sgid a final `*` matches carries an encoded slash, and
            // no part between them walks anywhere.
            guard expected == "*", isLast else { throw refused(misplacedSlash) }
            let parts = lowered.components(separatedBy: encodedSlash)
            if parts.contains(where: { $0.isEmpty || isDotSegment($0) }) {
                throw refused("has an empty or dot part between encoded slashes")
            }
        }
        let ok = expected == "*" ? (!stem.isEmpty && stem != ".json") : stem == expected
        guard ok else { throw refused("does not end in /\(pathSuffix)") }
    }

    // 7.
    return baseOrigin + path
}

/// `.` or `..` in any letter case or percent-encoding.
private func isDotSegment(_ segment: String) -> Bool {
    let dotted = segment.lowercased().replacingOccurrences(of: "%2e", with: ".")
    return dotted == "." || dotted == ".."
}

/// The link as a refusal may show it (SPEC §24, §9): never its userinfo, query
/// or fragment. Cut at the first "?" or "#"; a link with an "@" left (userinfo,
/// or something a parser might take for it) is not shown at all.
private func redactedLink(_ link: String) -> String? {
    let shown = String(link.prefix { $0 != "?" && $0 != "#" })
    return shown.contains("@") || shown.isEmpty ? nil : shown
}

extension BaseService {
    /// Validates a link against this service's client: its configured base URL
    /// and its account id. Called by every generated `...ByLink` method before
    /// it sends anything or fires any hook.
    package func linkTarget<Link: BasecampLink>(_ link: Link) throws -> String {
        try validateLink(
            link.url, kind: Link.kind, pathSuffix: Link.pathSuffix,
            baseURL: accountClient.client.config.baseURL,
            accountId: accountClient.accountId)
    }
}
