import Foundation

/// Configuration for a Basecamp SDK client.
///
/// Provides sensible defaults matching the other SDK implementations.
/// All properties are immutable after construction.
public struct BasecampConfig: Sendable {
    /// Base URL for the Basecamp API.
    public let baseURL: String

    /// User-Agent header value sent with every request.
    public let userAgent: String

    /// Whether to automatically retry on 429/503 responses.
    public let enableRetry: Bool

    /// Whether to enable ETag-based HTTP caching.
    public let enableCache: Bool

    /// Maximum number of pages to follow during pagination (safety cap).
    public let maxPages: Int

    /// Request timeout interval in seconds.
    public let timeoutInterval: TimeInterval

    /// Hosts that may use plain HTTP, lowercased (SPEC §9 "Development Hosts").
    ///
    /// For a local Basecamp reached from a physical device over a LAN name
    /// such as `3.basecamp.10.0.1.1.nip.io`, where the localhost carve-out
    /// cannot reach. Each entry is a bare host, matched exactly and
    /// case-insensitively against a URL's host, on any port: no wildcard and
    /// no suffix rule, so listing `a.test` does not admit `x.a.test`. It
    /// exempts those hosts from HTTPS only, never from the same-origin
    /// checks: a request, Link or redirect to a different listed host is
    /// refused as any other foreign origin is. The analogue of App Transport
    /// Security's `NSExceptionDomains`. Set it only in debug builds, and
    /// only in code: the SDK reads it from nowhere else.
    public let developmentHTTPHosts: Set<String>

    /// Web origins that are this client's Basecamp beyond the ones `baseURL`
    /// already implies: a staging, beta or local Basecamp's web app, such as
    /// `https://app.staging.example.com`. Production needs none.
    ///
    /// Basecamp writes some links (a message's `bookmark_url`) on its web
    /// origin, so the `...ByLink` methods refuse such a link until its origin
    /// is listed, and `AccountClient.resolveURL` reports it foreign. Listing
    /// an origin never sends it anything: a link's path goes to `baseURL`'s
    /// origin, credential and all, whatever origin it came on. The list is
    /// there to catch a mistake, a link from another environment or another
    /// site, which would otherwise act on whatever has the same path here.
    ///
    /// Each entry is a scheme and an authority with no path, matched exactly,
    /// port included: no wildcard, and no subdomain of a listed host. It is
    /// HTTPS, unless its host is localhost or in `developmentHTTPHosts`. Set
    /// it only in code: the SDK reads it from nowhere else.
    public let webOrigins: Set<String>

    /// SDK version string.
    public static let version = "0.44.0"

    /// Basecamp API version this SDK targets.
    public static let apiVersion = "2026-11-29"

    /// Default User-Agent header value.
    public static let defaultUserAgent = "basecamp-sdk-swift/\(version) (api:\(apiVersion))"

    /// Default base URL for the Basecamp API.
    public static let defaultBaseURL = "https://3.basecampapi.com"

    /// Creates a new configuration with the given options.
    ///
    /// - Parameters:
    ///   - baseURL: API base URL (default: `https://3.basecampapi.com`)
    ///   - userAgent: User-Agent header (default: `basecamp-sdk-swift/VERSION (api:API_VERSION)`)
    ///   - enableRetry: Enable automatic retry on 429/503 (default: `true`)
    ///   - enableCache: Enable ETag-based caching (default: `false`)
    ///   - maxPages: Maximum pages to follow (default: `10_000`)
    ///   - timeoutInterval: Request timeout in seconds (default: `30`)
    ///   - developmentHTTPHosts: Bare hosts that may use plain HTTP, for a
    ///     local server in a debug build (default: none). An entry that is
    ///     empty or carries a scheme, port, path, userinfo or `*` traps.
    ///   - webOrigins: Web origins that are this client's Basecamp beyond the
    ///     base URL's own, for a staging or local server (default: none). An
    ///     entry that is not a scheme and authority with no path, or is plain
    ///     HTTP for a host that may not use it, traps.
    public init(
        baseURL: String = defaultBaseURL,
        userAgent: String = defaultUserAgent,
        enableRetry: Bool = true,
        enableCache: Bool = false,
        maxPages: Int = 10_000,
        timeoutInterval: TimeInterval = 30,
        developmentHTTPHosts: Set<String> = [],
        webOrigins: Set<String> = []
    ) {
        // A non-positive cap is not a cap. `BaseService`'s pagination loops are
        // `for _ in 1..<maxPages`, and Swift traps forming a range whose upper
        // bound is below its lower bound — so `maxPages <= 0` already crashes,
        // but deep inside pagination, after page 1 has been fetched, with a
        // message about Range rather than about configuration. Reject it here,
        // at the call that wrote the mistake, the same way the SDK rejects a
        // non-HTTPS base URL and a non-numeric account ID. SPEC.md §2 step 5.
        precondition(maxPages > 0, "maxPages must be positive, got: \(maxPages)")
        // A malformed entry would silently match nothing, leaving the caller
        // debugging a refused base URL rather than the entry they mistyped.
        for entry in developmentHTTPHosts {
            if let refusal = Self.developmentHostRefusal(entry) {
                preconditionFailure("developmentHTTPHosts entry \"\(entry)\" \(refusal); give a bare host such as \"3.basecamp.10.0.1.1.nip.io\"")
            }
        }

        self.baseURL = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        self.userAgent = userAgent
        self.enableRetry = enableRetry
        self.enableCache = enableCache
        self.maxPages = maxPages
        self.timeoutInterval = timeoutInterval
        self.developmentHTTPHosts = Set(developmentHTTPHosts.map { $0.lowercased() })
        for entry in webOrigins {
            if let refusal = Origins.refusal(of: entry, developmentHosts: self.developmentHTTPHosts) {
                preconditionFailure("webOrigins entry \"\(entry)\" refused: \(refusal); give an origin such as \"https://app.example.com\"")
            }
        }
        self.webOrigins = webOrigins
    }

    /// Why `entry` is not a bare host, or nil when it is. The final check
    /// parses it with `URL(string:)`, the parser the transport dials with,
    /// so an entry is accepted only when that parser reads it back as exactly
    /// this host.
    static func developmentHostRefusal(_ entry: String) -> String? {
        if entry.isEmpty { return "is empty" }
        if entry.contains("*") { return "is a wildcard; entries match one host exactly" }
        if entry.contains("://") { return "carries a scheme" }
        if entry.contains("@") { return "carries userinfo" }
        if entry.contains(where: { "/?#\\".contains($0) }) { return "carries a path" }
        if entry.contains(where: { ":[]".contains($0) }) { return "carries a port; any port is allowed for a listed host" }
        if entry.unicodeScalars.contains(where: { $0.value <= 0x20 || $0.value >= 0x7F }) {
            return "has a space, control or non-ASCII character"
        }
        guard URL(string: "http://\(entry)/")?.host?.lowercased() == entry.lowercased() else {
            return "is not a bare host"
        }
        return nil
    }

    /// This configuration with its User-Agent replaced.
    func withUserAgent(_ userAgent: String) -> BasecampConfig {
        BasecampConfig(
            baseURL: baseURL, userAgent: userAgent, enableRetry: enableRetry,
            enableCache: enableCache, maxPages: maxPages, timeoutInterval: timeoutInterval,
            developmentHTTPHosts: developmentHTTPHosts, webOrigins: webOrigins)
    }
}
