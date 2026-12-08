import Foundation

/// Metadata about a paginated list response.
public struct ListMeta: Sendable, Equatable {
    /// Total number of items across all pages (from `X-Total-Count` header).
    public let totalCount: Int
    /// True when results are incomplete: items beyond `maxItems` were dropped,
    /// or the last fetched page still advertised a next `Link` (e.g. because
    /// `maxItems` or the page safety cap stopped pagination early).
    public let truncated: Bool

    public init(totalCount: Int = 0, truncated: Bool = false) {
        self.totalCount = totalCount
        self.truncated = truncated
    }
}

/// Options for controlling pagination behavior.
public struct PaginationOptions: Sendable {
    /// Maximum number of items to return across all pages.
    /// When nil or 0, all pages are fetched.
    public let maxItems: Int?

    /// Selects a single page. A positive `page` returns exactly that page in
    /// exactly one request: `Link: rel="next"` is not followed, and
    /// `ListMeta.truncated` reports whether a further page existed. When nil,
    /// 0, or negative, auto-pagination walks the whole collection.
    ///
    /// Only meaningful for operations whose endpoint honors `?page=`; the few
    /// list endpoints that return their whole collection at once never emit a
    /// next link, so pinning a page there changes nothing. See SPEC section 8.
    public let page: Int?

    public init(maxItems: Int? = nil, page: Int? = nil) {
        self.maxItems = maxItems
        self.page = page
    }
}

/// A paginated list result that conforms to `RandomAccessCollection`.
///
/// Acts like a Swift `Array` — supports `for-in`, `.count`, subscripting,
/// `.map()`, `.filter()`, and all other collection operations. The `.meta`
/// property provides pagination metadata.
///
/// ```swift
/// let todos = try await account.todos.list(todolistId: 456)
/// print("Showing \(todos.count) of \(todos.meta.totalCount) todos")
/// for todo in todos { print(todo.content) }
/// let titles = todos.map(\.content) // returns [String]
/// ```
public struct ListResult<Element: Sendable>: Sendable {
    /// The underlying items.
    public let items: [Element]
    /// Pagination metadata.
    public let meta: ListMeta

    /// Creates a new list result.
    public init(_ items: [Element], meta: ListMeta) {
        self.items = items
        self.meta = meta
    }

    /// Creates an empty list result.
    public init() {
        self.items = []
        self.meta = ListMeta()
    }
}

// MARK: - RandomAccessCollection

extension ListResult: RandomAccessCollection {
    public typealias Index = Int

    public var startIndex: Int { items.startIndex }
    public var endIndex: Int { items.endIndex }

    public subscript(position: Int) -> Element {
        items[position]
    }
}

// MARK: - Single-Page Reads

/// One page of a link-paginated list, read with a page sibling such as
/// `projects.listPage()` (SPEC section 8, "Single-Page Reads").
///
/// A page read sends exactly one request and returns that page's items with a
/// continuation for the page after it. The continuation is a plain string: a
/// caller can persist it (a cache, a scroll position) and pass the same string
/// back to the same page sibling later. Treat it as opaque; its form may change.
///
/// `Page` is a `RandomAccessCollection` over its items, so it supports
/// `for-in`, `.count`, subscripting and `.map()` like `ListResult`.
///
/// ```swift
/// let first = try await account.projects.listPage()
/// let saved: String? = first.next            // persist as a plain string
/// let second = try await account.projects.listPage(continuation: saved)
/// ```
public struct Page<Item: Sendable>: Sendable {
    /// This page's items, decoded exactly as the walking method decodes them.
    public let items: [Item]
    /// The continuation for the page after this one: the absolute URL of the
    /// response's `Link: rel="next"` target. Nil on the last page.
    public let next: String?
    /// The `X-Total-Count` header, or nil when the response did not carry one.
    /// Unlike `ListMeta.totalCount`, absent is not reported as 0.
    public let totalCount: Int?

    /// True when a further page exists (`next` is not nil).
    public var hasNext: Bool { next != nil }

    /// Creates a page.
    public init(_ items: [Item], next: String?, totalCount: Int?) {
        self.items = items
        self.next = next
        self.totalCount = totalCount
    }
}

extension Page: RandomAccessCollection {
    public typealias Index = Int

    public var startIndex: Int { items.startIndex }
    public var endIndex: Int { items.endIndex }

    public subscript(position: Int) -> Item {
        items[position]
    }
}

extension Page: Equatable where Item: Equatable {}

// MARK: - Pagination Utilities

/// Parses the next URL from a Link header.
///
/// Looks for `rel="next"` in the header value.
///
/// - Parameter linkHeader: The Link header value.
/// - Returns: The URL for the next page, or nil if not found.
/// Returns the contents of the first non-empty `<...>` pair, or nil if there is none.
///
/// Searching for `>` from after the `<` is what makes this correct: looking for
/// both independently from the start means a `>` that precedes the `<` yields
/// `end < start`, and the extraction silently fails for that part. It also
/// matches the leftmost-match semantics of `<([^>]+)>`, which is what the
/// TypeScript, Ruby and Python SDKs used to spell this with.
///
/// An empty `<>` is skipped rather than returned, because `[^>]+` requires at
/// least one character. That scan was O(1), so the loop stays linear overall.
func extractAngleBracketed(_ part: String) -> String? {
    var cursor = part.startIndex

    while let start = part[cursor...].firstIndex(of: "<") {
        let contentStart = part.index(after: start)
        guard let end = part[contentStart...].firstIndex(of: ">") else { return nil }

        if end > contentStart {
            return String(part[contentStart..<end])
        }
        cursor = contentStart
    }

    return nil
}

func parseNextLink(_ linkHeader: String?) -> String? {
    guard let linkHeader, !linkHeader.isEmpty else { return nil }

    for part in linkHeader.split(separator: ",") {
        let trimmed = part.trimmingCharacters(in: .whitespaces)
        if trimmed.contains("rel=\"next\""), let url = extractAngleBracketed(trimmed) {
            return url
        }
    }
    return nil
}

/// Resolves a possibly-relative URL against a base URL.
///
/// If target is already absolute, it is returned unchanged.
func resolveURL(base: String, target: String) -> String {
    guard let baseURL = URL(string: base) else { return target }
    guard let resolved = URL(string: target, relativeTo: baseURL) else { return target }
    return resolved.absoluteString
}

/// Checks whether two absolute URLs share the same origin (scheme + host + port).
///
/// Parses with `URL(string:)` — the SAME parser `HTTPClient` uses to dial —
/// so the guard can never disagree with the transport about which host a URL
/// targets. `URLComponents(string:)` is a distinct Foundation parser that can
/// diverge on malformed input (a parser-differential bypass).
func isSameOrigin(_ a: String, _ b: String) -> Bool {
    guard let urlA = URL(string: a),
          let urlB = URL(string: b),
          // Fail closed on scheme-less/host-less (relative) input.
          let schemeA = urlA.scheme?.lowercased(),
          let schemeB = urlB.scheme?.lowercased(),
          let hostA = urlA.host?.lowercased(),
          let hostB = urlB.host?.lowercased()
    else { return false }

    // Scheme and host are case-insensitive (RFC 3986); normalize before comparing.
    return schemeA == schemeB
        && hostA == hostB
        && (urlA.port ?? defaultPort(for: schemeA)) == (urlB.port ?? defaultPort(for: schemeB))
}

/// Parses the `X-Total-Count` header from a URL response.
func parseTotalCount(_ response: HTTPURLResponse) -> Int {
    guard let header = response.value(forHTTPHeaderField: "X-Total-Count"),
          let count = Int(header)
    else { return 0 }
    return count
}

/// Parses the `X-Total-Count` header for `Page.totalCount` (SPEC section 8,
/// Single-Page Reads, step 6): a non-negative decimal integer, digits only,
/// optionally surrounded by whitespace. Returns nil when the header is absent
/// or holds anything else (a sign, a separator, a negative or non-numeric
/// value, or a number too large for `Int`), so a `Page` can tell "no count"
/// from 0. `parseTotalCount`, which `ListMeta` uses, reports both as 0.
func parseTotalCountIfPresent(_ response: HTTPURLResponse) -> Int? {
    response.value(forHTTPHeaderField: "X-Total-Count").flatMap(parseNonNegativeCount)
}

/// The digits-only reading behind `parseTotalCountIfPresent`. `Int(_:)` alone
/// would accept a leading `+` or `-`, and reject surrounding whitespace.
func parseNonNegativeCount(_ value: String) -> Int? {
    let trimmed = value.trimmingCharacters(in: .whitespaces)
    guard !trimmed.isEmpty, trimmed.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) }) else {
        return nil
    }
    return Int(trimmed)
}

private func defaultPort(for scheme: String?) -> Int? {
    switch scheme {
    case "https": 443
    case "http": 80
    default: nil
    }
}

/// Checks whether a URL points to localhost over HTTP(S) (for dev/test carve-out).
///
/// Parses with `URL(string:)` — the SAME parser `HTTPClient` uses to dial —
/// see `isSameOrigin` for why the guard must not use a second parser.
func isLocalhost(_ urlString: String) -> Bool {
    guard let url = URL(string: urlString),
          var host = url.host?.lowercased() else { return false }
    // The carve-out is limited to HTTP(S) so credential guards fail closed on
    // any other scheme (e.g. ws://localhost).
    switch url.scheme?.lowercased() {
    case "http", "https": break
    default: return false
    }
    // Strip IPv6 brackets if the platform's URL.host retains them.
    if host.hasPrefix("["), host.hasSuffix("]") {
        host = String(host.dropFirst().dropLast())
    }
    return host == "localhost" || host == "127.0.0.1" || host == "::1" || host.hasSuffix(".localhost")
}

/// Whether a URL may use plain HTTP (SPEC §9): it is HTTP(S) and either
/// localhost-class (`isLocalhost`) or on a host named in
/// `developmentHosts` (`BasecampConfig.developmentHTTPHosts`, lowercased),
/// matched exactly on the host `URL(string:)` parses, any port.
///
/// A scheme exemption only. Localhost keeps its wider carve-out where callers
/// test `isLocalhost` alone; a listed host still has to pass every
/// same-origin check, so callers test this after (or beside) that check,
/// never in place of it.
package func permitsCleartext(_ urlString: String, developmentHosts: Set<String>) -> Bool {
    if isLocalhost(urlString) { return true }
    guard !developmentHosts.isEmpty,
          let url = URL(string: urlString),
          let host = url.host?.lowercased() else { return false }
    switch url.scheme?.lowercased() {
    case "http", "https": return developmentHosts.contains(host)
    default: return false
    }
}
