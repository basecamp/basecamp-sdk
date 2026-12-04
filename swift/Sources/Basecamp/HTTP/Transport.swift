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
    /// Used by `downloadURL` for both hops: the first, where the SDK reads the
    /// redirect itself, and the signed second, where a redirect is refused
    /// (SPEC §14 "Hop-2 Redirect Policy").
    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse)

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
}

/// Production transport that delegates to `URLSession`.
public struct URLSessionTransport: Transport, Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        // The task-level delegate strips every credential header when a
        // redirect leaves the original request's origin — URLSession would
        // otherwise forward it, leaking the bearer token to the foreign
        // Location target. A task delegate only shadows the session delegate
        // for the callbacks it implements (here: redirects), so the caller's
        // session delegate still handles auth challenges, pinning, metrics.
        try await session.data(for: request, delegate: CredentialSanitizingRedirectDelegate())
    }

    /// Loads an API request carrying per-call RequestOptions.
    ///
    /// With no caller headers and no `configure` this is `data(for:)`,
    /// unchanged. Otherwise a redirect that leaves the request's origin never
    /// carries what the caller added (SPEC §13 "Never across an origin"): the
    /// caller's header names are stripped from it along with `Authorization`,
    /// and when `configure` is set the redirect is not followed at all — the
    /// transport cannot tell what `configure` changed, so it cannot undo it,
    /// and the 3xx is returned as the response instead. Same-origin redirects
    /// are followed with every header intact.
    public func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
        guard !requestOptions.headers.isEmpty || requestOptions.configure != nil else {
            return try await data(for: request)
        }
        let delegate = CredentialSanitizingRedirectDelegate(
            callerHeaderNames: Array(requestOptions.headers.keys),
            refusesCrossOrigin: requestOptions.configure != nil)
        return try await session.data(for: request, delegate: delegate)
    }

    /// Sends a `RequestBody` (SPEC §13 "Bodies"): bytes as `httpBody`, a file
    /// or stream as `httpBodyStream`, opened here — so once per attempt — and
    /// again if URLSession asks for a fresh stream (a same-origin redirect, an
    /// auth challenge). Progress comes from the task delegate's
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

/// The only headers a redirect that leaves the API origin keeps: the SDK's
/// descriptive ones. Everything else is dropped, because an `AuthStrategy` is
/// caller code and anything it set (`Authorization`, `Cookie`, a signature
/// header) is a credential whatever its name (SPEC §13 "Redirect Handling").
/// Keeping a short list of what may cross, rather than recording what the
/// strategy added, holds for a strategy that overwrote a descriptive header too.
let crossOriginRedirectHeaders: Set<String> = ["user-agent", "accept", "content-type"]

/// Strips credentials from a redirect request when it leaves the origin of the
/// original request: every header but `crossOriginRedirectHeaders` (so
/// `Authorization`, `Cookie` and anything else the auth strategy set), plus
/// `callerHeaderNames` — the request-options headers the caller added
/// (SPEC §13), which never cross an origin either, even under a descriptive
/// name. Factored out of the delegate so the policy is unit-testable without
/// a live URLSession.
func sanitizedRedirectRequest(
    _ request: URLRequest, originalURL: URL?, callerHeaderNames: [String] = []
) -> URLRequest {
    guard isSameOriginRedirect(request, originalURL: originalURL) else {
        var stripped = request
        // Each name is removed explicitly: assigning `allHTTPHeaderFields` a
        // filtered dictionary leaves the old fields in place.
        for name in (request.allHTTPHeaderFields ?? [:]).keys
        where !crossOriginRedirectHeaders.contains(name.lowercased()) {
            stripped.setValue(nil, forHTTPHeaderField: name)
        }
        for name in callerHeaderNames {
            stripped.setValue(nil, forHTTPHeaderField: name)
        }
        return stripped
    }
    return request
}

/// The redirect policy for a request carrying request options: same-origin
/// hops are followed untouched; a cross-origin hop is refused (nil, so the 3xx
/// surfaces) when `configure` ran, and otherwise followed with
/// `Authorization` and the caller's header names stripped.
func redirectRequest(
    _ request: URLRequest, originalURL: URL?, callerHeaderNames: [String], refusesCrossOrigin: Bool
) -> URLRequest? {
    if refusesCrossOrigin, !isSameOriginRedirect(request, originalURL: originalURL) {
        return nil
    }
    return sanitizedRedirectRequest(request, originalURL: originalURL, callerHeaderNames: callerHeaderNames)
}

private func isSameOriginRedirect(_ request: URLRequest, originalURL: URL?) -> Bool {
    guard let target = request.url?.absoluteString,
          let original = originalURL?.absoluteString else { return false }
    return isSameOrigin(target, original)
}

/// URLSession delegate that follows redirects but, when the target is a
/// different origin than the original request, keeps only the SDK's
/// descriptive headers (and drops a caller header even under one of those
/// names), so neither a credential the auth strategy set nor what the caller
/// added travels to a foreign host. With `refusesCrossOrigin` it does not follow such a redirect.
private final class CredentialSanitizingRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let callerHeaderNames: [String]
    private let refusesCrossOrigin: Bool
    /// The upload body, for progress and for a fresh stream on demand.
    private let body: RequestBody?
    private let lock = NSLock()
    // Guarded by `lock`.
    private var lastReported: Int64 = -1

    init(callerHeaderNames: [String] = [], refusesCrossOrigin: Bool = false, body: RequestBody? = nil) {
        self.callerHeaderNames = callerHeaderNames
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
        completionHandler(redirectRequest(
            request, originalURL: task.originalRequest?.url,
            callerHeaderNames: callerHeaderNames, refusesCrossOrigin: refusesCrossOrigin))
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
