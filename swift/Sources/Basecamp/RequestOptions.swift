import Foundation

/// A caller-defined key for a value carried in ``RequestOptions``.
///
/// Declare one type per value your transport understands; its `Value` is the
/// type that value has. The SDK never reads, copies, logs or serializes a value
/// — it only hands the whole ``RequestOptions`` to
/// ``Transport/data(for:requestOptions:)`` (SPEC §13 "Per-Call Request Options").
///
/// ```swift
/// enum CachePolicyKey: RequestOptionKey {
///     typealias Value = MyCachePolicy
/// }
/// ```
public protocol RequestOptionKey {
    /// The type of the value stored under this key.
    associatedtype Value: Sendable
}

/// Per-call options carried, unread, to the caller's ``Transport`` on every
/// request a call makes: each retry attempt and every page a walk fetches
/// (SPEC §13 "Per-Call Request Options").
///
/// Every generated operation takes a trailing
/// `requestOptions: RequestOptions = .init()`. The empty default changes
/// nothing: same requests, same headers.
///
/// - Values (set with ``with(_:_:)``, read with the subscript): opaque,
///   keyed by ``RequestOptionKey`` types the caller defines. Never read by the
///   SDK and never put on the wire by it.
/// - ``headers``: extra request headers sent on every request the call makes.
///   `Authorization`, `User-Agent`, `Accept` and `Content-Type` are the
///   SDK's (compared case-insensitively); naming one, a name that is not an
///   RFC 9110 token, or a value containing CR, LF or NUL is a `usage` error
///   thrown before any request is sent.
/// - ``configure``: runs on the `URLRequest` just before each send, after the
///   SDK's own headers and the caller's ``headers``; it may change anything
///   but the request's origin (scheme, host, port), its method and its
///   `Idempotency-Key`. Changing any of them (adding or removing the key
///   included) is a `usage` error and that request is not sent; on a retry
///   the call ends there. A caller's own key goes in ``headers``.
///
/// Caller headers and `configure` apply only to API-origin requests; the
/// download helpers do not take request options. Two caller header names that
/// differ only by case are a `usage` error. ``URLSessionTransport`` strips
/// the caller's header names, with `Authorization`, from a redirect that
/// leaves the origin, and does not follow such a redirect at all when
/// `configure` is set, since it cannot tell what `configure` changed.
public struct RequestOptions: Sendable {
    private var values: [ObjectIdentifier: any Sendable]

    /// Extra headers sent on every request the call makes. A same-named header
    /// the SDK set but does not own (such as an ETag-cache `If-None-Match`) is
    /// replaced; an owned header is refused with a `usage` error.
    public var headers: [String: String]

    /// Mutates the native request just before each send — every retry attempt
    /// and every page — after the SDK's last word on it. It may change anything
    /// but the origin, the method and the `Idempotency-Key`; a changed scheme,
    /// host, port or method, or an added, removed or changed key, is a `usage`
    /// error and that request is not sent.
    public var configure: (@Sendable (inout URLRequest) -> Void)?

    /// Creates request options. The no-argument form is the empty default.
    public init(
        headers: [String: String] = [:],
        configure: (@Sendable (inout URLRequest) -> Void)? = nil
    ) {
        self.values = [:]
        self.headers = headers
        self.configure = configure
    }

    /// Returns a copy carrying `value` under `key`.
    public func with<K: RequestOptionKey>(_ key: K.Type, _ value: K.Value) -> RequestOptions {
        var copy = self
        copy[key] = value
        return copy
    }

    /// The value stored under `key`, or nil.
    public subscript<K: RequestOptionKey>(_ key: K.Type) -> K.Value? {
        get { values[ObjectIdentifier(key)] as? K.Value }
        set { values[ObjectIdentifier(key)] = newValue }
    }

    /// The value stored under `key`, or nil. Same as the subscript.
    public func value<K: RequestOptionKey>(for key: K.Type) -> K.Value? {
        self[key]
    }

    /// True when there are no values, no headers and no `configure` hook.
    public var isEmpty: Bool {
        values.isEmpty && headers.isEmpty && configure == nil
    }

    // MARK: - SDK internals

    /// True when a call may share the client's caches (`CampfireIndex`):
    /// no value but a default cache policy (an app's identity rides in
    /// values), no `configure`, and no caller `Cache-Control`. Any of those
    /// can change what a read sees, so its answer is not everyone's.
    package var sharesClientCaches: Bool {
        configure == nil
            && !headers.keys.contains { $0.caseInsensitiveCompare("Cache-Control") == .orderedSame }
            && values.keys.allSatisfy {
                $0 == ObjectIdentifier(CachePolicy.Key.self) || $0 == ObjectIdentifier(PageWalk.Key.self)
                    || $0 == ObjectIdentifier(FreshnessMode.Key.self)
            }
            && (self[CachePolicy.Key.self] ?? .default) == .default
            // require can fail a read, and omit changes what it may see.
            && (self[FreshnessMode.Key.self] ?? .automatic) == .automatic
    }

    /// Headers the SDK sets itself; a caller header naming one is refused.
    static let ownedHeaders: Set<String> = ["authorization", "user-agent", "accept", "content-type"]

    /// SPEC §13 "Transport headers": framing and routing are the transport's.
    /// One list in every SDK, whatever URLSession would let through: it drops
    /// some of these silently and sends others, letting a caller reframe or
    /// reroute the request.
    static let transportHeaders: Set<String> = [
        "host", "content-length", "transfer-encoding", "connection", "keep-alive", "upgrade", "expect", "te", "trailer",
    ]

    /// Refuses headers the SDK owns or the HTTP stack cannot send safely.
    /// Run once per call, before any request is sent.
    func validate() throws {
        var seen: Set<String> = []
        for (name, value) in headers {
            guard Self.isToken(name) else {
                throw BasecampError.usage(
                    message: "Request option header name is not a valid HTTP token: \(BasecampError.truncate(name))",
                    hint: nil)
            }
            if Self.ownedHeaders.contains(name.lowercased()) {
                throw BasecampError.usage(
                    message: "Request option header \(name) is set by the SDK and cannot be overridden",
                    hint: "Use RequestOptions.configure to change the request directly")
            }
            if Self.transportHeaders.contains(name.lowercased()) {
                throw BasecampError.usage(
                    message: "Request option header \(name) is managed by the HTTP transport (framing or routing) and cannot be set per call",
                    hint: nil)
            }
            // A dictionary keeps "X-Trace" and "x-trace" apart, but HTTP does
            // not: which value won would depend on iteration order.
            guard seen.insert(name.lowercased()).inserted else {
                throw BasecampError.usage(
                    message: "Request option header \(name) is given more than once, differing only by case",
                    hint: nil)
            }
            if value.unicodeScalars.contains(where: { $0 == "\r" || $0 == "\n" || $0 == "\0" }) {
                throw BasecampError.usage(
                    message: "Request option header \(name) has a value containing CR, LF or NUL",
                    hint: nil)
            }
        }
        // SPEC §13 "Idempotency Keys": a key a server would ignore is refused
        // on any request, so no caller believes a create keyed that was not.
        try IdempotencyKey.validate(headers)
    }

    /// True when the caller sent its own validator (`If-None-Match` or
    /// `If-Modified-Since`), so the request is the caller's conditional GET
    /// and the ETag cache leaves it alone: adds nothing, answers no 304 from
    /// its store and stores nothing (SPEC §13, §17).
    var hasConditionalHeader: Bool {
        headers.keys.contains(where: Self.isConditionalHeaderName)
    }

    static func isConditionalHeaderName(_ name: String) -> Bool {
        name.caseInsensitiveCompare("If-None-Match") == .orderedSame
            || name.caseInsensitiveCompare("If-Modified-Since") == .orderedSame
    }

    /// The request as the transport receives it: caller headers set over the
    /// SDK's (replacing a same-named non-owned one), then `configure`.
    ///
    /// Throws `usage` when `configure` moved the request to another origin
    /// (or left it without one): caller code may change anything on the
    /// request but where it goes, so the credentials the SDK attached never
    /// leave the API origin. Called before each send, so nothing is sent.
    /// The method and the `Idempotency-Key` are held the same way
    /// (`configured(_:)`).
    func applied(to request: URLRequest) throws -> URLRequest {
        guard !headers.isEmpty || configure != nil else { return request }
        var withHeaders = request
        for (name, value) in headers {
            withHeaders.setValue(value, forHTTPHeaderField: name)
        }
        return try configured(withHeaders)
    }

    /// `configure` alone, with its origin, method and `Idempotency-Key`
    /// checks, over a request that already carries its headers: the default
    /// executor's, whose `ExecutorRequest.headers` already hold the caller's
    /// as the executor passed them on. Re-setting them from these options
    /// would undo a wrapping executor's change to one.
    ///
    /// Every send that runs `configure` runs it here (each attempt, each
    /// page, the keyless resend, a wrapped `DefaultExecutor`'s), so every
    /// limit holds on all of them. Thrown before the send and outside any
    /// retry's catch: a refused attempt is the call's `usage` error, never
    /// retried, probed or followed by another send.
    func configured(_ request: URLRequest) throws -> URLRequest {
        var applied = request
        if let configure {
            configure(&applied)
            guard let before = request.url?.absoluteString,
                  let after = applied.url?.absoluteString,
                  isSameOrigin(before, after) else {
                throw BasecampError.usage(
                    message: "RequestOptions.configure changed the request's origin (scheme, host or port)",
                    hint: "configure may change anything on the request but where it is sent, its method and its Idempotency-Key")
            }
            // Retry eligibility and the cache were decided for this method: a
            // GET's retries applied to a write would repeat it when a response is lost.
            guard (applied.httpMethod ?? "GET").uppercased() == (request.httpMethod ?? "GET").uppercased() else {
                throw BasecampError.usage(
                    message: "RequestOptions.configure may not change the request's method",
                    hint: "configure may change anything on the request but where it is sent, its method and its Idempotency-Key")
            }
            // SPEC §13 "Idempotency Keys": the key is the SDK's, as the method
            // is. Absent is a value: adding one is a change too.
            guard applied.value(forHTTPHeaderField: IdempotencyKey.headerName)
                    == request.value(forHTTPHeaderField: IdempotencyKey.headerName) else {
                throw BasecampError.usage(
                    message: "RequestOptions.configure may not add, remove or change the request's Idempotency-Key",
                    hint: "pass your own key as a caller header in RequestOptions.headers instead")
            }
        }
        return applied
    }

    /// RFC 9110 §5.6.2 `token`: one or more tchar.
    private static func isToken(_ name: String) -> Bool {
        guard !name.isEmpty else { return false }
        return name.unicodeScalars.allSatisfy { scalar in
            switch scalar {
            case "a"..."z", "A"..."Z", "0"..."9":
                return true
            case "!", "#", "$", "%", "&", "'", "*", "+", "-", ".", "^", "_", "`", "|", "~":
                return true
            default:
                return false
            }
        }
    }
}
