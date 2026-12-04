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

    /// Shorthand for `cache: InMemoryCache()` (SPEC §17). Ignored when
    /// `cache` is set.
    public let enableCache: Bool

    /// The response store (SPEC §17): `InMemoryCache`, `FileCache`, or your
    /// own `ResponseCache`. Nil (the default) with `enableCache` false means
    /// no store.
    public let cache: (any ResponseCache)?

    /// The partition this client's cache entries live in — a user id, an
    /// account-and-user pair. Nil derives one from the credential, which a
    /// refreshed token changes. Required with a persistent store; must be
    /// non-empty and must not begin with `credential:`. A violation is a
    /// usage error the client initializer traps on (it does not throw).
    public let cacheIdentity: String?

    /// Maximum number of pages to follow during pagination (safety cap).
    public let maxPages: Int

    /// Request timeout interval in seconds.
    public let timeoutInterval: TimeInterval

    /// SDK version string.
    public static let version = "0.40.0"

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
    ///   - enableCache: Enable the in-memory response cache (default: `false`)
    ///   - cache: A response store; wins over `enableCache` (default: none)
    ///   - cacheIdentity: The cache partition name (default: derived from the credential)
    ///   - maxPages: Maximum pages to follow (default: `10_000`)
    ///   - timeoutInterval: Request timeout in seconds (default: `30`)
    public init(
        baseURL: String = defaultBaseURL,
        userAgent: String = defaultUserAgent,
        enableRetry: Bool = true,
        enableCache: Bool = false,
        cache: (any ResponseCache)? = nil,
        cacheIdentity: String? = nil,
        maxPages: Int = 10_000,
        timeoutInterval: TimeInterval = 30
    ) {
        // A non-positive cap is not a cap. `BaseService`'s pagination loops are
        // `for _ in 1..<maxPages`, and Swift traps forming a range whose upper
        // bound is below its lower bound — so `maxPages <= 0` already crashes,
        // but deep inside pagination, after page 1 has been fetched, with a
        // message about Range rather than about configuration. Reject it here,
        // at the call that wrote the mistake, the same way the SDK rejects a
        // non-HTTPS base URL and a non-numeric account ID. SPEC.md §2 step 5.
        precondition(maxPages > 0, "maxPages must be positive, got: \(maxPages)")

        self.baseURL = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        self.userAgent = userAgent
        self.enableRetry = enableRetry
        self.enableCache = enableCache
        self.cache = cache
        self.cacheIdentity = cacheIdentity
        self.maxPages = maxPages
        self.timeoutInterval = timeoutInterval
    }

    /// The store this configuration asks for, after SPEC §17's construction
    /// checks: `cacheIdentity` non-empty and not `credential:`-prefixed, and
    /// named whenever the store is persistent. Throws `BasecampError.usage`.
    func resolvedCache() throws -> (any ResponseCache)? {
        if let cacheIdentity {
            if cacheIdentity.isEmpty {
                throw BasecampError.usage(message: "cacheIdentity must not be empty", hint: nil)
            }
            if cacheIdentity.hasPrefix("credential:") {
                throw BasecampError.usage(
                    message: "cacheIdentity must not begin with \"credential:\", which names derived partitions",
                    hint: nil)
            }
        }
        let store = cache ?? (enableCache ? InMemoryCache() : nil)
        if let store, store.persistent, cacheIdentity == nil {
            throw BasecampError.usage(
                message: "A persistent response cache needs a cacheIdentity",
                hint: "Name the identity (a user id, say) so entries survive token refresh and can be cleared")
        }
        return store
    }
}
