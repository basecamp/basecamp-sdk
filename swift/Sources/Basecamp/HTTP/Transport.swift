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
    /// (a cache policy, a tracing tag) and are never read by the SDK, except
    /// its own `CachePolicy.Key` (SPEC §17).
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
}

extension Transport {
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
        // The task-level delegate strips the Authorization header when a
        // redirect leaves the original request's origin — URLSession would
        // otherwise forward it, leaking the bearer token to the foreign
        // Location target. A task delegate only shadows the session delegate
        // for the callbacks it implements (here: redirects), so the caller's
        // session delegate still handles auth challenges, pinning, metrics.
        try await session.data(for: request, delegate: CredentialSanitizingRedirectDelegate())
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

/// Strips credentials from a redirect request when it leaves the origin of the
/// original request, mirroring the Go SDK's redirect policy. Factored out of
/// the delegate so the policy is unit-testable without a live URLSession.
func sanitizedRedirectRequest(_ request: URLRequest, originalURL: URL?) -> URLRequest {
    guard let target = request.url?.absoluteString,
          let original = originalURL?.absoluteString,
          isSameOrigin(target, original) else {
        var stripped = request
        stripped.setValue(nil, forHTTPHeaderField: "Authorization")
        return stripped
    }
    return request
}

/// URLSession delegate that follows redirects but strips the Authorization
/// header when the redirect target is a different origin than the original
/// request, so the bearer token never travels to a foreign host.
private final class CredentialSanitizingRedirectDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(sanitizedRedirectRequest(request, originalURL: task.originalRequest?.url))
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
