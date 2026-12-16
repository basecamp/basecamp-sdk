import Foundation

/// Abstraction over URL loading for testability.
///
/// Matches the iOS team's `Transporter` protocol pattern from core-ios-networking.
/// Production code uses `URLSessionTransport`; tests use `MockTransport`.
public protocol Transport: Sendable {
    /// Loads data for the given request.
    ///
    /// - Parameter request: The URL request to execute.
    /// - Returns: A tuple of the response data and URL response.
    func data(for request: URLRequest) async throws -> (Data, URLResponse)

    /// Loads data for an API request, with the per-call ``RequestOptions`` the
    /// caller attached to the operation (SPEC §13 "Per-Call Request Options").
    ///
    /// The SDK calls this entry point for every API request — each retry
    /// attempt and every page of a walk — with the same options. The caller's
    /// headers and `configure` hook have already been applied to `request`;
    /// the options' values are here for a transport that understands them
    /// (a cache policy, a tracing tag) and are never read by the SDK.
    ///
    /// The default implementation ignores the options and forwards to
    /// `data(for:)`, so a transport that has no use for them needs no change.
    func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse)

    /// Loads data for the given request without following redirects.
    ///
    /// Used by `downloadURL`'s first hop, the authenticated API request whose
    /// redirect the SDK reads itself, and called on `signedDownloadTransport`
    /// for the second, where a redirect is refused (SPEC §14 "Hop-2 Redirect
    /// Policy").
    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse)

    /// The transport `downloadURL` sends its second hop on: the GET to the
    /// signed storage URL the API redirected to (SPEC §14 "Hop Transports").
    ///
    /// That hop is not an API request and must carry no credential, so by
    /// default it does not go through this transport at all: whatever this
    /// transport adds to a request (an `Authorization` header, a cookie, a
    /// session's default headers) would reach the storage host. The default
    /// implementation returns a transport the SDK owns, on a `URLSession`
    /// with no default headers, no cookie or credential storage, no
    /// `URLCache` and no delegate. `URLSessionTransport` returns one derived
    /// from its own session's configuration (see there).
    ///
    /// Return your own only when you need hop 2 on your networking stack — a
    /// pinned or mTLS session, a proxy, a test double — and then return one
    /// that adds nothing to the request: the SDK calls only its
    /// `dataNoRedirect(for:)`, with a bare GET carrying the SDK's configured
    /// timeout, and never authenticates, retries or redirects it. Returning
    /// `self` is right only for a transport that adds nothing itself.
    var signedDownloadTransport: any Transport { get }

    /// Loads an API request whose body is a `RequestBody` the caller built —
    /// a file, a stream, or bytes whose upload progress it wants (SPEC §13
    /// "Bodies"). Called once per attempt, so a retry re-opens the body.
    /// `Content-Type` and, when the length is known, `Content-Length` are
    /// already set on `request`.
    ///
    /// The default implementation sets the body as `httpBody` (bytes) or
    /// `httpBodyStream` (a file or stream, opened here), forwards to
    /// `data(for:requestOptions:)`, and reports the whole length as sent once
    /// a response arrives.
    func data(for request: URLRequest, body: RequestBody, requestOptions: RequestOptions) async throws -> (Data, URLResponse)
}

extension Transport {
    /// Sends the body through `data(for:requestOptions:)`; see the requirement.
    public func data(
        for request: URLRequest, body: RequestBody, requestOptions: RequestOptions
    ) async throws -> (Data, URLResponse) {
        var outgoing = request
        if case .data(let data) = body.source {
            outgoing.httpBody = data
        } else {
            outgoing.httpBodyStream = try body.makeStream()
        }
        let result = try await data(for: outgoing, requestOptions: requestOptions)
        if let length = body.length { body.onProgress?(length, length) }
        return result
    }

    /// Ignores the options and forwards to `data(for:)`.
    public func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
        try await data(for: request)
    }

    /// The SDK's own bare transport, shared by every client; see the
    /// requirement.
    public var signedDownloadTransport: any Transport { SignedDownloadTransport.shared }
}

/// Production transport that delegates to `URLSession`.
///
/// `URLSessionTransport()` sends over a session with no `URLCache`, so the
/// SDK's ETag cache (`BasecampConfig.enableCache`) is the only cache and sees
/// the origin's 304 itself. `URLSession.shared`'s URLCache would answer that
/// 304 with its own stored 200, and `observe` could never say `notModified`.
/// A session you pass keeps its configuration; a request the ETag cache
/// validates still bypasses that session's URLCache (SPEC §13 "Revalidated
/// responses").
///
/// A download's second hop, to the signed storage URL, never rides the
/// session itself (see `signedDownloadTransport`).
public struct URLSessionTransport: Transport, Sendable {
    private let session: URLSession
    /// The bare session download hop 2 rides, derived from `session` on first
    /// use; nil for `init()`, whose hop 2 rides the shared bare session.
    /// A reference, so copies of this transport share one derived session.
    private let signedDownload: DerivedSignedDownloadTransport?

    /// Sends over the SDK's own session: `URLSessionConfiguration.default`
    /// with no `URLCache` and `.reloadIgnoringLocalCacheData`.
    public init() {
        self.session = Self.uncachedSession
        self.signedDownload = nil
    }

    public init(session: URLSession) {
        self.session = session
        self.signedDownload = DerivedSignedDownloadTransport(from: session)
    }

    /// Download hop 2's transport (SPEC §14 "Hop Transports"): a session built
    /// from this transport's session's configuration with its request-level
    /// layers removed — no `httpAdditionalHeaders`, no cookie storage, no
    /// credential storage, no `URLCache`, no `protocolClasses` — and no
    /// delegate. Proxy, TLS settings, timeouts and the rest of the
    /// configuration carry over.
    ///
    /// The session's delegate does not: a delegate is where a session answers
    /// auth challenges, and it cannot be split from the one that pins
    /// certificates or presents a client identity. A session that pins (or
    /// does mTLS) loses that on hop 2. To keep it, wrap this transport in your
    /// own conformer and return `URLSessionTransport(session: storageSession)`
    /// from `signedDownloadTransport`, where `storageSession` has your
    /// delegate and adds nothing to a request.
    ///
    /// `URLSessionTransport()` returns the SDK's shared bare session.
    public var signedDownloadTransport: any Transport {
        signedDownload?.transport ?? SignedDownloadTransport.shared
    }

    /// One session for every `URLSessionTransport()`: a session per transport
    /// would never be invalidated. `.default` keeps `URLSession.shared`'s
    /// cookie and credential storage; only the cache goes. Download hop 2
    /// never rides it (`signedDownloadTransport`).
    static let uncachedSession: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }()

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        // The task-level delegate strips every credential header when a
        // redirect leaves the original request's origin — URLSession would
        // otherwise forward it, leaking the bearer token to the foreign
        // Location target. A task delegate only shadows the session delegate
        // for the callbacks it implements (here: redirects), so the caller's
        // session delegate still handles auth challenges, pinning, metrics.
        try await session.data(for: request, delegate: CredentialSanitizingRedirectDelegate(
            authHeaderNames: Set(HTTPClient.recordedAuthHeaderNames(in: request))))
    }

    /// Loads an API request carrying per-call RequestOptions.
    ///
    /// With no caller headers and no `configure` this is `data(for:)`,
    /// unchanged. Otherwise a redirect that leaves the request's origin never
    /// carries what the caller added (SPEC §13 "Never across an origin"): the
    /// caller's header names are stripped from it along with `Authorization`,
    /// and when `configure` is set the redirect is not followed at all — the
    /// transport cannot tell what `configure` changed, so it cannot undo it,
    /// and the 3xx is returned as the response instead. A read's same-origin
    /// redirect is followed with every header intact, the credential included
    /// (`restoringCredentials`), while the chain stays on the origin; a write's
    /// redirect is not followed on any origin, and its 3xx is the response
    /// (`redirectRequest`, SPEC §13 "Redirect Handling").
    public func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
        guard !requestOptions.headers.isEmpty || requestOptions.configure != nil else {
            return try await data(for: request)
        }
        let delegate = CredentialSanitizingRedirectDelegate(
            callerHeaderNames: Array(requestOptions.headers.keys),
            authHeaderNames: Set(HTTPClient.recordedAuthHeaderNames(in: request)),
            refusesCrossOrigin: requestOptions.configure != nil)
        return try await session.data(for: request, delegate: delegate)
    }

    /// Sends a `RequestBody` (SPEC §13 "Bodies"): bytes as `httpBody`, a file
    /// or stream as `httpBodyStream`, opened here — so once per attempt — and
    /// again if URLSession asks for a fresh stream (an auth challenge; a write's
    /// redirect is never followed, so never for a 307 or 308). Progress comes from the task delegate's
    /// `didSendBodyData` where the platform reports it (Apple platforms; on
    /// Linux FoundationNetworking, as far as it does), and a final report of
    /// the whole length is made once the response arrives if the last one
    /// fell short. The redirect policy is the same as `data(for:requestOptions:)`.
    public func data(
        for request: URLRequest, body: RequestBody, requestOptions: RequestOptions
    ) async throws -> (Data, URLResponse) {
        var outgoing = request
        if case .data(let data) = body.source {
            outgoing.httpBody = data
        } else {
            outgoing.httpBodyStream = try body.makeStream()
        }
        let delegate = CredentialSanitizingRedirectDelegate(
            callerHeaderNames: Array(requestOptions.headers.keys),
            authHeaderNames: Set(HTTPClient.recordedAuthHeaderNames(in: request)),
            refusesCrossOrigin: requestOptions.configure != nil,
            body: body)
        let result = try await session.data(for: outgoing, delegate: delegate)
        delegate.finishProgress()
        return result
    }

    public func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
        // A task-level delegate on the caller's own session, exactly as
        // `data(for:)` sanitizes credentials above: it shadows only the redirect
        // callback, so the session delegate's auth challenges, certificate
        // pinning and metrics still apply. This used to build a one-shot session
        // that inherited the caller's configuration but not its delegate, which
        // silently dropped a pinning or mTLS policy on hop 1 — and would have on
        // hop 2 once it moved onto this entry point (#809).
        try await session.data(for: request, delegate: RedirectBlockingDelegate())
    }
}

/// The only headers a redirect that leaves the API origin may keep: the SDK's
/// descriptive ones. Everything else is dropped, because an `AuthStrategy` is
/// caller code and anything it set (`Authorization`, `Cookie`, a signature
/// header) is a credential whatever its name (SPEC §13 "Redirect Handling").
/// Even these are dropped when the strategy set or changed them (the names
/// `HTTPClient.authenticateRecording` records on the request), and
/// `Content-Type` crosses only with a body.
let crossOriginRedirectHeaders: Set<String> = ["user-agent", "accept", "content-type"]

/// Strips credentials from a redirect request when it leaves the origin of the
/// original request: every header but `crossOriginRedirectHeaders` (so
/// `Authorization`, `Cookie` and anything else the auth strategy set), any
/// of those the strategy set or changed (`authHeaderNames`, lower-cased),
/// `Content-Type` unless a body goes with the hop, plus `callerHeaderNames` —
/// the request-options headers the caller added (SPEC §13), which never cross
/// an origin either, even under a descriptive name. `hasBody` defaults to
/// whether the redirect request carries one. Factored out of the delegate so
/// the policy is unit-testable without a live URLSession.
func sanitizedRedirectRequest(
    _ request: URLRequest, originalURL: URL?, callerHeaderNames: [String] = [],
    authHeaderNames: Set<String> = [], hasBody: Bool? = nil
) -> URLRequest {
    guard isSameOriginRedirect(request, originalURL: originalURL) else {
        var stripped = request
        let bodyCrosses = hasBody ?? (request.httpBody != nil || request.httpBodyStream != nil)
        // Each name is removed explicitly: assigning `allHTTPHeaderFields` a
        // filtered dictionary leaves the old fields in place.
        for name in (request.allHTTPHeaderFields ?? [:]).keys {
            let lower = name.lowercased()
            let keeps = crossOriginRedirectHeaders.contains(lower)
                && !authHeaderNames.contains(lower)
                && (lower != "content-type" || bodyCrosses)
            if !keeps { stripped.setValue(nil, forHTTPHeaderField: name) }
        }
        for name in callerHeaderNames {
            stripped.setValue(nil, forHTTPHeaderField: name)
        }
        return stripped
    }
    return request
}

/// The redirect policy of `URLSessionTransport`: a hop from https down to
/// http is never followed (nil, so the 3xx surfaces), since it would send the
/// request in plaintext, nor is one to a URL carrying userinfo; a write's
/// redirect is refused on any origin; a read's
/// same-origin hop is followed with the credential it was sent with
/// (`restoringCredentials`); a read's cross-origin hop is refused when
/// `configure` ran, and otherwise followed with `Authorization` and the
/// caller's header names stripped.
/// `redirectedFrom` is the URL that answered with the 3xx, `originalRequest`
/// the request as the SDK sent it, and `chainLeftOrigin` whether an earlier hop
/// of this task, or this one's source, was off the original origin.
func redirectRequest(
    _ request: URLRequest, originalURL: URL?, callerHeaderNames: [String], refusesCrossOrigin: Bool,
    authHeaderNames: Set<String> = [], hasBody: Bool? = nil, redirectedFrom: URL? = nil,
    originalRequest: URLRequest? = nil, chainLeftOrigin: Bool = false
) -> URLRequest? {
    if isDowngrade(from: redirectedFrom, to: request.url) {
        return nil
    }
    // A Location carrying userinfo, on any origin, is not followed, as Go
    // refuses it: URLSession would answer the host's challenge with it, and
    // hooks and logs would render it. The 3xx surfaces, and its error names
    // the Location's origin only.
    if carriesUserinfo(request.url) {
        return nil
    }
    // A write's redirect is not followed, on any origin: the 3xx is its
    // answer (SPEC §13 "Redirect Handling", one rule in every SDK). bc3 302s a
    // recurring schedule entry's PUT to its occurrence, which takes a PUT as a
    // one-off edit of that occurrence, so a followed write could change what
    // the caller never named, with whatever the hop keeps (the caller's
    // headers, a cookie or a signature among them, or every header, where
    // FoundationNetworking copies them); URLSession may also turn the hop into
    // a GET, whose answer would read as the write's.
    if let method = originalRequest?.httpMethod?.uppercased(), method != "GET", method != "HEAD" {
        return nil
    }
    if refusesCrossOrigin, !isSameOriginRedirect(request, originalURL: originalURL) {
        return nil
    }
    let sanitized = sanitizedRedirectRequest(
        request, originalURL: originalURL, callerHeaderNames: callerHeaderNames,
        authHeaderNames: authHeaderNames, hasBody: hasBody)
    return restoringCredentials(
        sanitized, originalRequest: originalRequest, authHeaderNames: authHeaderNames,
        chainLeftOrigin: chainLeftOrigin)
}

/// Puts the credential back on a same-origin redirect of a read (SPEC §13
/// "Redirect Handling"). Apple's URLSession drops `Authorization` from every
/// redirect it builds, same-origin included, so without this a same-origin 302
/// (bc3's recurring schedule entry, to its occurrence) is re-sent
/// unauthenticated and answers 401, where Go, TypeScript and Kotlin keep it.
///
/// The headers restored are `Authorization` and every header the auth strategy
/// set (`authHeaderNames`), with the values `originalRequest` carried: the
/// redirect is part of the same attempt, so it is sent with the credential that
/// attempt was authenticated with rather than by running the strategy again.
///
/// Only while the chain has stayed on the original origin (`chainLeftOrigin`
/// false, and this hop's target same-origin with `originalRequest`): a chain
/// that left it was stripped on the way out and never gets the credential back,
/// on any later hop home, since those hops were addressed by the other host.
/// And only for a GET or HEAD: a write's redirect is refused on any origin
/// (`redirectRequest`).
func restoringCredentials(
    _ request: URLRequest, originalRequest: URLRequest?, authHeaderNames: Set<String>,
    chainLeftOrigin: Bool
) -> URLRequest {
    let method = originalRequest?.httpMethod?.uppercased() ?? "GET"
    let credentialNames = authHeaderNames.union(["authorization"])
    guard !chainLeftOrigin, method == "GET" || method == "HEAD",
          let originalRequest, let original = originalRequest.url?.absoluteString,
          let target = request.url?.absoluteString, isSameOrigin(target, original) else {
        return request
    }
    var restored = request
    for name in credentialNames {
        if let value = originalRequest.value(forHTTPHeaderField: name) {
            restored.setValue(value, forHTTPHeaderField: name)
        }
    }
    return restored
}

/// Whether a URL carries userinfo, an empty one ("https://:@host") included.
func carriesUserinfo(_ url: URL?) -> Bool {
    guard let url else { return false }
    if url.user != nil || url.password != nil { return true }
    guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return false }
    return components.percentEncodedUser != nil || components.percentEncodedPassword != nil
}

/// Whether a hop goes from https down to http (SPEC §13 "Redirect Handling").
func isDowngrade(from source: URL?, to target: URL?) -> Bool {
    source?.scheme?.lowercased() == "https" && target?.scheme?.lowercased() == "http"
}

private func isSameOriginRedirect(_ request: URLRequest, originalURL: URL?) -> Bool {
    guard let target = request.url?.absoluteString,
          let original = originalURL?.absoluteString else { return false }
    return isSameOrigin(target, original)
}

/// URLSession delegate that follows redirects, never from https down to
/// http, but, when the target is a different origin than the original request, keeps only the SDK's
/// descriptive headers (and drops a caller header even under one of those
/// names), so neither a credential the auth strategy set nor what the caller
/// added travels to a foreign host. With `refusesCrossOrigin` it does not follow such a redirect.
private final class CredentialSanitizingRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let callerHeaderNames: [String]
    private let authHeaderNames: Set<String>
    private let refusesCrossOrigin: Bool
    /// The upload body, for progress and for a fresh stream on demand.
    private let body: RequestBody?
    private let lock = NSLock()
    // Guarded by `lock`.
    private var lastReported: Int64 = -1
    // Guarded by `lock`: whether a hop of this task has left the original
    // request's origin. Once set it stays set (`restoringCredentials`).
    private var leftOrigin = false

    init(
        callerHeaderNames: [String] = [], authHeaderNames: Set<String> = [],
        refusesCrossOrigin: Bool = false, body: RequestBody? = nil
    ) {
        self.callerHeaderNames = callerHeaderNames
        self.authHeaderNames = authHeaderNames
        self.refusesCrossOrigin = refusesCrossOrigin
        self.body = body
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64
    ) {
        report(totalBytesSent)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        needNewBodyStream completionHandler: @escaping (InputStream?) -> Void
    ) {
        completionHandler(try? body?.makeStream())
    }

    /// Reports the whole length once the response is in, unless the delegate
    /// already reported it.
    func finishProgress() {
        guard let length = body?.length else { return }
        report(length)
    }

    private func report(_ sent: Int64) {
        guard let body, let onProgress = body.onProgress else { return }
        let shouldReport = lock.withLock { () -> Bool in
            guard sent > lastReported else { return false }
            lastReported = sent
            return true
        }
        if shouldReport { onProgress(sent, body.length) }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // A redirect that keeps the method (307/308) resends the body, which
        // URLSession may supply through needNewBodyStream rather than on the
        // new request; one that turns it into a GET drops it.
        let method = request.httpMethod?.uppercased() ?? "GET"
        let bodyFollows = request.httpBody != nil || request.httpBodyStream != nil
            || (body != nil && method != "GET" && method != "HEAD")
        // A direct-upload PUT is never redirected, on this origin or another
        // (DirectUploadRedirects): the 3xx is its answer.
        guard !DirectUploadRedirects.refusesRedirect(of: task.originalRequest) else {
            completionHandler(nil)
            return
        }
        let redirectedFrom = response.url ?? task.currentRequest?.url
        let original = task.originalRequest?.url?.absoluteString
        let hopLeaves = [redirectedFrom?.absoluteString, request.url?.absoluteString].contains { url in
            guard let url, let original else { return true }
            return !isSameOrigin(url, original)
        }
        let chainLeftOrigin = lock.withLock { () -> Bool in
            leftOrigin = leftOrigin || hopLeaves
            return leftOrigin
        }
        completionHandler(redirectRequest(
            request, originalURL: task.originalRequest?.url,
            callerHeaderNames: callerHeaderNames, refusesCrossOrigin: refusesCrossOrigin,
            authHeaderNames: authHeaderNames, hasBody: bodyFollows,
            redirectedFrom: redirectedFrom, originalRequest: task.originalRequest,
            chainLeftOrigin: chainLeftOrigin))
    }
}

/// URLSession delegate that blocks all redirects, causing the redirect response
/// to be returned directly to the caller.
private final class RedirectBlockingDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        // Return nil to block the redirect and return the 3xx response as-is
        completionHandler(nil)
    }
}

// MARK: - Download hop 2

/// The configuration download hop 2 rides (SPEC §14 "Hop Transports"):
/// `base` copied, with every request-level layer removed — default headers,
/// cookies (none stored, none sent, none accepted), stored credentials, the
/// URLCache and the app's own `URLProtocol` classes (the platform's stay),
/// any of which can put a credential on a request. Connection-level settings (proxy, TLS versions,
/// timeouts, connectivity) carry over. `base` is not changed.
func signedDownloadConfiguration(from base: URLSessionConfiguration) -> URLSessionConfiguration {
    // URLSessionConfiguration is a class: copy explicitly rather than rely on
    // URLSession.configuration's documented copy.
    let configuration = base.copy() as! URLSessionConfiguration
    configuration.httpAdditionalHeaders = nil
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.httpCookieAcceptPolicy = .never
    configuration.urlCredentialStorage = nil
    configuration.urlCache = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    // The platform's own handlers only: an app's URLProtocol class can add
    // headers to every request it loads.
    configuration.protocolClasses = URLSessionConfiguration.default.protocolClasses
    return configuration
}

/// Download hop 2's transport: one `URLSession` with no delegate, sending
/// each request unchanged and following no redirect. Its own hop 2 is itself.
final class SignedDownloadTransport: Transport, @unchecked Sendable {
    /// The SDK's own, for every transport that names none: never invalidated,
    /// like `URLSessionTransport.uncachedSession`.
    static let shared = SignedDownloadTransport(
        session: URLSession(configuration: signedDownloadConfiguration(from: .default)), owned: false)

    let session: URLSession
    private let owned: Bool

    /// `owned`: invalidate the session when this transport goes.
    init(session: URLSession, owned: Bool) {
        self.session = session
        self.owned = owned
    }

    deinit {
        // Lets a task still running finish; none can start, since whoever
        // started one holds this transport until it ends.
        if owned { session.finishTasksAndInvalidate() }
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await dataNoRedirect(for: request)
    }

    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request, delegate: RedirectBlockingDelegate())
    }

    var signedDownloadTransport: any Transport { self }
}

/// The derived hop-2 transport of a `URLSessionTransport(session:)`, built on
/// first use so a transport that never downloads builds no session. One per
/// transport (copies share it), invalidated when the last copy goes; a
/// session per download would pay a new connection pool and TLS handshake
/// each time.
private final class DerivedSignedDownloadTransport: @unchecked Sendable {
    private let base: URLSession
    private let lock = NSLock()
    // Guarded by `lock`.
    private var built: SignedDownloadTransport?

    init(from base: URLSession) { self.base = base }

    var transport: SignedDownloadTransport {
        lock.withLock {
            if let built { return built }
            let made = SignedDownloadTransport(
                session: URLSession(configuration: signedDownloadConfiguration(from: base.configuration)),
                owned: true)
            built = made
            return made
        }
    }
}
