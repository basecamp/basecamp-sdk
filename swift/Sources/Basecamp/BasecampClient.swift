import Foundation

/// The main entry point for the Basecamp SDK.
///
/// Creates an HTTP client configured with authentication, retry,
/// caching, and hooks. Use `forAccount(_:)` to get an `AccountClient`
/// bound to a specific Basecamp account.
///
/// Make one client per signed-in user and share it. Its read-your-writes
/// tokens (``freshAfter``) live in the client: its reads show what it just
/// wrote, and a second client's may not, even over the same executor or cache.
/// Its account clients all share them.
///
/// ```swift
/// let client = BasecampClient(
///     accessToken: "your-token",
///     userAgent: "my-app/1.0 (you@example.com)"
/// )
///
/// let account = client.forAccount("12345")
/// let projects = try await account.projects.list()
/// ```
public final class BasecampClient: Sendable {
    /// The client configuration.
    public let config: BasecampConfig

    /// The hooks for observability.
    public let hooks: any BasecampHooks

    /// The internal HTTP client used by all services.
    package let httpClient: HTTPClient

    /// Whether upload progress (`RequestBody/onProgress`) is reported as
    /// bytes go out on this client (SPEC §13 "Bodies"): the app executor's
    /// `RequestExecutor/supportsUploadProgress`, or, with no executor, true
    /// when the transport is `URLSessionTransport`. Show an indeterminate
    /// state when false; progress may never fire.
    public var supportsUploadProgress: Bool { httpClient.supportsUploadProgress }

    /// The client's read-your-writes tokens (SPEC §13 "Read-Your-Writes
    /// Tokens"), shared by every account client it makes. The SDK captures a
    /// write's `Fresh-After` token and sends it back on the reads that follow,
    /// so the server answers them from data that reflects the write; this
    /// handle is for traffic the SDK does not send. `tokens()` lists the live
    /// ones, `absorb(_:)` adds one received elsewhere, `clear()` drops them.
    public var freshAfter: FreshAfterJar { httpClient.freshAfter }

    /// State a target above core keeps for this client's lifetime, one value
    /// per type (the Campfire index, `CampfireIndex.swift`). Core cannot name
    /// those types, so it holds them by type here. Not part of the public surface.
    package let storage = ClientStorage()

    /// Creates a client with a static access token.
    ///
    /// - Parameters:
    ///   - accessToken: OAuth access token string.
    ///   - userAgent: Required User-Agent identifying your app (e.g., "MyApp/1.0 (you@example.com)").
    ///   - config: Configuration options (defaults are sensible for most uses).
    ///   - hooks: Optional observability hooks.
    public convenience init(
        accessToken: String,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil
    ) {
        self.init(
            tokenProvider: StaticTokenProvider(accessToken),
            userAgent: userAgent,
            config: config,
            hooks: hooks
        )
    }

    /// Creates a client with a custom token provider.
    ///
    /// Use this initializer for token refresh scenarios.
    ///
    /// - Parameters:
    ///   - tokenProvider: A provider that returns access tokens.
    ///   - userAgent: Required User-Agent identifying your app.
    ///   - config: Configuration options.
    ///   - hooks: Optional observability hooks.
    ///   - transport: Optional custom transport (for testing).
    public convenience init(
        tokenProvider: any TokenProvider,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil,
        transport: (any Transport)? = nil
    ) {
        self.init(
            auth: BearerAuth(tokenProvider: tokenProvider),
            userAgent: userAgent,
            config: config,
            hooks: hooks,
            transport: transport
        )
    }

    /// Creates a client with a custom authentication strategy.
    ///
    /// Use this initializer for non-Bearer authentication schemes
    /// such as cookie-based auth, API keys, or mutual TLS.
    ///
    /// - Parameters:
    ///   - auth: An authentication strategy applied to every request.
    ///   - userAgent: Required User-Agent identifying your app.
    ///   - config: Configuration options.
    ///   - hooks: Optional observability hooks.
    ///   - transport: Optional custom transport (for testing).
    public convenience init(
        auth: any AuthStrategy,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil,
        transport: (any Transport)? = nil
    ) {
        self.init(
            auth: auth, userAgent: userAgent, config: config, hooks: hooks,
            transport: transport, executor: nil)
    }

    /// Creates a client that sends every API request through the app's own
    /// `RequestExecutor` (SPEC §13 "Request Executor").
    ///
    /// The SDK's own policy steps aside entirely: it never authenticates (so
    /// no token is needed here), never retries — each call, and each page of a
    /// walk, is exactly one `execute`, whatever comes back — and keeps no
    /// cache and no redirect policy. It still builds and validates the request,
    /// maps the response (SPEC §6), decodes it, walks pages and fires hooks:
    /// `onRequestStart`/`onRequestEnd` once around each `execute` with
    /// attempt 1, and never `onRetry`. A call whose request options carry
    /// `configure` is refused with `usage` before `execute`.
    ///
    /// There is no API transport parameter: the transport belongs to the
    /// default executor (wrap a `DefaultExecutor` to keep it). The download
    /// helpers send hop 1 through the executor and fetch the signed hop 2
    /// themselves, unauthenticated, never through the executor (SPEC §14 "Hop
    /// Transports"): by default on the SDK's own bare `URLSession` (no default
    /// headers, cookies, credential storage or delegate).
    ///
    /// - Parameters:
    ///   - signedDownloadTransport: The transport hop 2 rides, as given: the
    ///     SDK calls its `dataNoRedirect(for:)` with a bare GET carrying
    ///     `config.timeoutInterval`, and does not consult its own
    ///     `signedDownloadTransport`. So `URLSessionTransport(session:)` here
    ///     sends on that session itself, delegate (pinning, client
    ///     certificate) included; give it one that adds nothing to a request.
    ///     Nil: the SDK's shared bare session.
    /// - Throws: `BasecampError/usage(message:hint:)` when `config` enables
    ///   the ETag cache, which belongs to the default executor: silently
    ///   ignoring it would leave the caller believing it applied.
    public convenience init(
        executor: any RequestExecutor,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil,
        signedDownloadTransport: (any Transport)? = nil
    ) throws {
        // The one public initializer that can throw refuses a non-HTTPS base
        // URL here; the others cannot add `throws` without breaking every
        // caller, so `init(auth:…)` still traps on the same check.
        if let refusal = Self.baseURLRefusal(config) {
            throw BasecampError.usage(message: refusal, hint: Self.baseURLHint)
        }
        guard !config.enableCache else {
            throw BasecampError.usage(
                message: "enableCache cannot be combined with a RequestExecutor: the ETag cache belongs to the default executor",
                hint: "Cache in your executor, or wrap a DefaultExecutor built with enableCache")
        }
        // Under an executor the client's transport carries hop 2 alone, and
        // HTTPClient sends it on that transport's signedDownloadTransport:
        // naming the given one there carries hop 2 on it as given.
        self.init(
            auth: ExecutorOwnsAuth(), userAgent: userAgent, config: config, hooks: hooks,
            transport: signedDownloadTransport.map { ExecutorSignedDownloadTransport(given: $0) },
            executor: executor)
    }

    private init(
        auth: any AuthStrategy,
        userAgent: String,
        config: BasecampConfig,
        hooks: (any BasecampHooks)?,
        transport: (any Transport)?,
        executor: (any RequestExecutor)?
    ) {
        let effectiveConfig = config.withUserAgent(userAgent)
        let effectiveHooks = hooks ?? NoopHooks()
        let effectiveTransport = transport ?? URLSessionTransport()
        let cache = config.enableCache ? ETagCache() : nil

        // Validate base URL uses HTTPS. A trap, not a throw: the public
        // initializers that reach here without throwing cannot gain `throws`
        // without breaking their callers (the executor one has already thrown).
        if let refusal = Self.baseURLRefusal(effectiveConfig) {
            preconditionFailure(refusal)
        }

        self.config = effectiveConfig
        self.hooks = effectiveHooks
        self.httpClient = HTTPClient(
            transport: effectiveTransport,
            authStrategy: auth,
            config: effectiveConfig,
            hooks: effectiveHooks,
            cache: cache,
            appExecutor: executor
        )
    }

    /// Why `config`'s base URL is refused, or nil: it must use HTTPS, save
    /// the carve-out `permitsCleartext` makes (localhost, loopback,
    /// `*.localhost`, and `developmentHTTPHosts`). A string `URL(string:)`
    /// cannot parse is not refused here, as before.
    static func baseURLRefusal(_ config: BasecampConfig) -> String? {
        guard let url = URL(string: config.baseURL) else { return nil }
        if url.scheme?.lowercased() == "https" { return nil }
        if permitsCleartext(config.baseURL, developmentHosts: config.developmentHTTPHosts) { return nil }
        return "Base URL must use HTTPS: \(config.baseURL)"
    }

    static let baseURLHint =
        "Use an https base URL; for a local server in a debug build, name its host in BasecampConfig.developmentHTTPHosts."

    /// Returns an `AccountClient` bound to the specified Basecamp account.
    ///
    /// The account ID must be a numeric string (e.g., "12345"). This matches
    /// the account ID in your Basecamp URL.
    ///
    /// ```swift
    /// let account = client.forAccount("12345")
    /// let projects = try await account.projects.list()
    /// ```
    ///
    /// - Parameter accountId: The Basecamp account ID.
    /// - Returns: An `AccountClient` for the specified account.
    public func forAccount(_ accountId: String) -> AccountClient {
        precondition(!accountId.isEmpty, "Account ID must not be empty")
        precondition(accountId.allSatisfy(\.isNumber), "Account ID must be numeric, got: \(accountId)")

        return AccountClient(client: self, accountId: accountId)
    }
}

/// Per-client values keyed by their type, created on first use.
package final class ClientStorage: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [ObjectIdentifier: any Sendable] = [:]

    package init() {}

    /// The client's `T`, made by `make` the first time it is asked for.
    package func value<T: Sendable>(_ make: () -> T) -> T {
        lock.withLock {
            if let existing = values[ObjectIdentifier(T.self)] as? T { return existing }
            let made = make()
            values[ObjectIdentifier(T.self)] = made
            return made
        }
    }
}

/// An executor client's transport when the app named hop 2's (SPEC §14 "Hop
/// Transports"): it carries nothing but hop 2, and names the given transport
/// for it, so that transport's own `signedDownloadTransport` is not
/// consulted. The API entry points are never reached under an executor; they
/// forward rather than trap.
private struct ExecutorSignedDownloadTransport: Transport {
    let given: any Transport

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await given.dataNoRedirect(for: request)
    }

    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await given.dataNoRedirect(for: request)
    }

    var signedDownloadTransport: any Transport { given }
}
