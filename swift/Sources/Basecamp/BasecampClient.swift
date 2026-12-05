import Foundation

/// The main entry point for the Basecamp SDK.
///
/// Creates an HTTP client configured with authentication, retry,
/// caching, and hooks. Use `forAccount(_:)` to get an `AccountClient`
/// bound to a specific Basecamp account.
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
    /// There is no transport parameter: the transport belongs to the default
    /// executor (wrap a `DefaultExecutor` to keep it). The download helpers
    /// send hop 1 through the executor and fetch the signed hop 2 themselves,
    /// unauthenticated, on the SDK's own bare `URLSession` (no default
    /// headers, cookies, credential storage or delegate), never through the
    /// executor.
    ///
    /// - Throws: `BasecampError/usage(message:hint:)` when `config` enables
    ///   the ETag cache, which belongs to the default executor: silently
    ///   ignoring it would leave the caller believing it applied.
    public convenience init(
        executor: any RequestExecutor,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil
    ) throws {
        try self.init(executor: executor, userAgent: userAgent, config: config, hooks: hooks, signedDownloadTransport: nil)
    }

    /// The executor initializer with the hop-2 transport injectable, for tests.
    convenience init(
        executor: any RequestExecutor,
        userAgent: String,
        config: BasecampConfig,
        hooks: (any BasecampHooks)?,
        signedDownloadTransport: (any Transport)?
    ) throws {
        guard !config.enableCache else {
            throw BasecampError.usage(
                message: "enableCache cannot be combined with a RequestExecutor: the ETag cache belongs to the default executor",
                hint: "Cache in your executor, or wrap a DefaultExecutor built with enableCache")
        }
        self.init(
            auth: ExecutorOwnsAuth(), userAgent: userAgent, config: config, hooks: hooks,
            transport: signedDownloadTransport, executor: executor)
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

        // Validate base URL uses HTTPS, with the shared localhost carve-out
        // (loopback, *.localhost per RFC 6761, HTTP(S)-only) for dev/test.
        if let url = URL(string: effectiveConfig.baseURL) {
            if url.scheme?.lowercased() != "https" && !isLocalhost(effectiveConfig.baseURL) {
                preconditionFailure("Base URL must use HTTPS: \(effectiveConfig.baseURL)")
            }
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
