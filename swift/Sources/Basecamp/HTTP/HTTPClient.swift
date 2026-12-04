import Foundation

/// Internal HTTP client that wraps a `Transport` with authentication,
/// retry with exponential backoff, the response cache (SPEC §17), and hooks
/// lifecycle.
///
/// This is the workhorse of the SDK. It handles the full request lifecycle:
/// 1. Token injection (Bearer auth + User-Agent)
/// 2. Hooks notifications (request start/end)
/// 3. Response cache: validators, 304 answers, store updates
/// 4. Retry with exponential backoff + jitter on 429/503
package final class HTTPClient: Sendable {
    private let transport: any Transport
    private let authStrategy: any AuthStrategy
    private let config: BasecampConfig
    private let hooks: any BasecampHooks
    /// The response store (SPEC §17), or nil when caching is off.
    let store: (any ResponseCache)?
    /// The configured partition name, or nil to derive one per credential.
    private let cacheIdentity: String?
    /// Clears run so far, so a GET in flight across one stores nothing.
    private let clearLedger = ClearLedger()

    /// True when the client has a response store.
    package var hasStore: Bool { store != nil }

    private static let maxJitterMs: UInt64 = 100
    private static let defaultBaseDelayMs: UInt64 = 1_000

    /// Ceiling on the backoff term (SPEC §7, "Backoff Ceiling"). Jitter is
    /// added after the clamp, so the longest single backoff sleep is this plus
    /// ``maxJitterMs``.
    static let maxBackoffDelayMs: UInt64 = 30_000

    /// HTTP methods that are naturally idempotent and therefore always
    /// retry-eligible (SPEC §7). Hoisted to a static constant so the retry gate
    /// on the hot path does not allocate a `Set` per request.
    private static let retryableMethods: Set<String> = ["GET", "HEAD", "PUT", "DELETE"]

    /// The download hop-1 retry policy (SPEC §14): a fixed three attempts when
    /// retry is enabled, retrying network errors plus these statuses — never
    /// 500, which stays aligned with the main GET loop's declared-set
    /// discipline rather than the error taxonomy's broader "all 5xx retryable"
    /// flag. Backoff is exponential from ``defaultBaseDelayMs``, honoring
    /// `Retry-After` at every status in that set. The signed second hop is exempt: no retry, no auth.
    private static let downloadMaxAttempts = 3
    private static let downloadRetryOn: Set<Int> = [429, 502, 503, 504]

    /// Raised by the response-type guard when a `Transport` hands back a
    /// `URLResponse` that is not an `HTTPURLResponse`.
    ///
    /// It needs its own type rather than reusing `BasecampError.network`.
    /// Since #567 the retry loops route a transport-thrown `.network` to the
    /// retry branch, and a non-HTTP response is a deterministic programming
    /// error — retrying it three times just repeats it. This type never
    /// escapes the SDK: every site that raises it surfaces
    /// ``invalidResponseType`` instead, so the public error contract is
    /// exactly what it was.
    private struct InvalidResponseTypeError: Error {}

    /// The caller-facing error for a non-HTTP `URLResponse`. Unchanged from
    /// before #567 — same case, same message.
    private static var invalidResponseType: BasecampError {
        .network(message: "Invalid response type", cause: nil)
    }

    /// Whether a thrown error is the transport reporting a connectivity
    /// failure, and therefore eligible for the retry branch (SPEC §7).
    ///
    /// `Transport` is `public` and documented as a seam, so a consumer wiring
    /// in their own networking stack will normalize connection resets and
    /// timeouts into `BasecampError.network` — that is precisely the
    /// classification §6 defines for the condition, `retryable: true`. Before
    /// #567 both retry loops classified *every* `BasecampError` out of the
    /// transport as terminal, so the more carefully an implementer read the
    /// error taxonomy, the more certainly they disabled their own retries.
    ///
    /// Any other `BasecampError` (`.auth`, `.usage`, `.api`, …) is the
    /// transport's own final verdict on the request and stays terminal on
    /// sight, as does ``InvalidResponseTypeError``, which is not a transport
    /// failure at all.
    private static func isTransportNetworkFailure(_ error: any Error) -> Bool {
        guard let basecampError = error as? BasecampError else { return true }
        if case .network = basecampError { return true }
        return false
    }

    /// Whether an error represents cooperative cancellation.
    ///
    /// Swift concurrency raises `CancellationError`, but `URLSession` reports a
    /// cancelled task as `URLError(.cancelled)` — so checking only the former
    /// would treat a real cancelled download as a retryable network blip and
    /// spend the whole budget on a request the caller already abandoned.
    ///
    /// It also looks *through* ``BasecampError/network(message:cause:)``. A
    /// `Transport` that normalizes its failures into the SDK's own taxonomy —
    /// the shape #567 exists to support — reports a cancelled request as
    /// `.network(cause: CancellationError())` or `.network(cause:
    /// URLError(.cancelled))`. Testing only the outer type would classify one
    /// cancellation two ways: terminal when raw, retried (announced, slept on,
    /// re-authenticated, re-sent) when wrapped. Classifying a network error by
    /// meaning rather than by type is the whole point of #567, and cancellation
    /// is part of that meaning.
    ///
    /// The walk is bounded rather than recursive: the `cause` chain is
    /// caller-supplied, and a cycle in it must not hang the retry loop.
    private static func isCancellation(_ error: any Error) -> Bool {
        var current: (any Error)? = error

        for _ in 0..<maxCauseChainDepth {
            guard let candidate = current else { return false }
            if candidate is CancellationError { return true }
            if (candidate as? URLError)?.code == .cancelled { return true }
            guard let basecampError = candidate as? BasecampError,
                  case .network(_, let cause) = basecampError else { return false }
            current = cause
        }

        return false
    }

    /// How far ``isCancellation(_:)`` walks a `.network` cause chain. Any real
    /// chain is one or two links deep; the bound is what keeps a caller-built
    /// cycle from spinning.
    private static let maxCauseChainDepth = 8

    /// SPEC §9 projection of a download transport error's cause: the raw error
    /// renders the URL it failed on, and download URLs carry credentials, so it
    /// is never chained. Cancellation is the one meaning the chain must keep —
    /// ``isCancellation(_:)`` reads through `.network` causes — so it survives
    /// as a fresh, URL-free instance of the same shape; everything else is
    /// severed.
    private static func projectedDownloadCause(_ error: any Error) -> (any Error)? {
        guard isCancellation(error) else { return nil }
        if (error as? URLError)?.code == .cancelled { return URLError(.cancelled) }
        return CancellationError()
    }

    /// The error a download transport failure becomes for hooks and the
    /// caller alike (SPEC §9): the fixed `.network` message with a projected
    /// cause. A transport that already speaks `.network` is projected the
    /// same way — its own message may render the URL it failed on, which on
    /// this flow is the credential — so the #567 message passthrough does not
    /// apply to download hops.
    private static func projectedDownloadError(_ error: any Error, message: String) -> BasecampError {
        .network(message: message, cause: projectedDownloadCause(error))
    }

    /// SPEC §9 projection of an API-request transport failure, for the cause
    /// chain, the retry hook and cancellation alike. `URLError` carries the
    /// failing URL in its `userInfo` — `NSURLErrorFailingURLErrorKey`, its
    /// string twin, and the session task's own description — and Swift's
    /// default rendering of `.network(message:cause:)` prints all of it, query
    /// included. The error is rebuilt from parts this SDK chooses: the same
    /// code, so ``isCancellation(_:)`` and a caller's own `URLError` matching
    /// classify it as before, and the failing URL
    /// as origin and path — never its query, userinfo or fragment. A transport
    /// that already speaks `.network` (#567) keeps its message and has its
    /// cause projected the same way, to the same depth bound
    /// ``isCancellation(_:)`` walks. Any other error is the transport's own
    /// diagnostic and passes through unchanged.
    static func projectedTransportError(_ error: any Error, depth: Int = 0) -> any Error {
        if let urlError = error as? URLError {
            // Nothing the transport wrote survives — not even its description,
            // which a custom Transport can build around the URL; the code is
            // the diagnostic, and Foundation describes it on its own.
            var userInfo: [String: Any] = [:]
            let failingURL = urlError.failingURL?.absoluteString
                ?? urlError.userInfo[NSURLErrorFailingURLStringErrorKey] as? String
            if let failingURL, let projected = URL(string: stripQueryAndFragment(failingURL)) {
                userInfo[NSURLErrorFailingURLErrorKey] = projected
                userInfo[NSURLErrorFailingURLStringErrorKey] = projected.absoluteString
            }
            return URLError(urlError.code, userInfo: userInfo)
        }
        if let basecampError = error as? BasecampError, case .network(let message, let cause) = basecampError {
            guard let cause, depth < maxCauseChainDepth else { return BasecampError.network(message: message, cause: nil) }
            return BasecampError.network(message: message, cause: projectedTransportError(cause, depth: depth + 1))
        }
        return error
    }

    /// SPEC §9 projection of a credential-bearing URL for rendering: the origin
    /// from a successful parse — scheme, host and any non-default port, with
    /// an IPv6 host bracketed — or the fixed token when no complete origin
    /// exists.
    private static func urlOriginForDisplay(_ url: String) -> String {
        guard let components = URLComponents(string: url),
              let scheme = components.scheme,
              let host = components.host, !host.isEmpty
        else { return "unparsable" }
        let renderedHost = host.contains(":") ? "[\(host)]" : host
        let defaultPort: Int? = switch scheme.lowercased() {
        case "https": 443
        case "http": 80
        default: nil
        }
        let port = components.port.flatMap { $0 == defaultPort ? nil : ":\($0)" } ?? ""
        return "\(scheme)://\(renderedHost)\(port)"
    }

    /// Renders a download URL for hooks: origin and path only — no userinfo
    /// (a configured base URL can carry one), no query (where a signed
    /// credential rides), no fragment (SPEC §9). Rebuilt from a parse; a URL
    /// with no complete origin renders as the fixed token, never as any of
    /// its own text.
    private static func stripQueryAndFragment(_ url: String) -> String {
        guard var components = URLComponents(string: url),
              components.scheme != nil,
              let host = components.host, !host.isEmpty
        else { return "unparsable" }
        // Cleared on the components rather than re-interpolated, so a host or
        // path with a percent-encoded delimiter keeps its encoding instead of
        // being reparsed as a query, fragment or userinfo boundary.
        components.user = nil
        components.password = nil
        components.query = nil
        components.fragment = nil
        return components.string ?? "unparsable"
    }

    /// Converts a backoff interval to nanoseconds without trapping.
    ///
    /// `UInt64(_:)` on an out-of-range `Double` is a runtime trap, not an
    /// error. The parser already saturates a `Retry-After` at
    /// ``BasecampError/maxRetryAfterSeconds`` (SPEC §6), whose nanosecond
    /// product is inside `UInt64`, so the same bound here is a
    /// representability guard for a value that arrived some other way — not
    /// the day-long policy cap this used to apply, which SPEC §7 forbids: a
    /// client that silently caps a server's instruction retries sooner than
    /// the origin asked for.
    private static func sleepNanoseconds(_ seconds: TimeInterval) -> UInt64 {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        return UInt64(min(seconds, Double(BasecampError.maxRetryAfterSeconds)) * 1_000_000_000)
    }

    package init(
        transport: any Transport,
        authStrategy: any AuthStrategy,
        config: BasecampConfig,
        hooks: any BasecampHooks,
        store: (any ResponseCache)?
    ) {
        self.transport = transport
        self.authStrategy = authStrategy
        self.config = config
        self.hooks = hooks
        self.store = store
        self.cacheIdentity = config.cacheIdentity
    }

    // MARK: - Cached exchanges

    /// What a request came back with, and whether the store supplied its body.
    package struct Exchange: Sendable {
        package let data: Data
        package let response: HTTPURLResponse
        /// Set when the body came from the store rather than the wire.
        let storeAnswer: StoreAnswer?
    }

    /// A body the store supplied: which entry, and how it was reached.
    struct StoreAnswer: Sendable {
        enum Kind: Sendable { case cacheOnly, notModified }
        let partition: String
        let url: String
        let kind: Kind
    }

    /// The cache's verdict on a request before it is sent.
    private enum CachePlan {
        /// The store has no part in this request.
        case bypass
        /// Answered from the store; nothing is sent.
        case answered(Exchange)
        /// Send, then update the store; `entry` answers a 304.
        case send(partition: String, url: String, entry: CachedResponse?)
    }

    /// Performs an HTTP request with full lifecycle (auth, retry, cache, hooks).
    ///
    /// - Parameters:
    ///   - method: HTTP method.
    ///   - url: Full URL string.
    ///   - body: Optional request body data.
    ///   - retryConfig: Optional per-operation retry configuration.
    ///   - idempotent: Whether the operation's effect is idempotent. Retries are
    ///     gated on this so non-idempotent POSTs are attempted exactly once; the
    ///     default is `false` so a caller that omits it never over-retries.
    ///   - requestOptions: The call's per-call options (SPEC §13), validated
    ///     once here and handed to the transport on every attempt.
    /// - Returns: A tuple of (data, HTTPURLResponse).
    package func performRequest(
        method: String,
        url: String,
        body: Data? = nil,
        contentType: String? = nil,
        retryConfig: RetryConfig? = nil,
        idempotent: Bool = false,
        requestOptions: RequestOptions = .init()
    ) async throws -> (Data, HTTPURLResponse) {
        try await send(
            method: method, url: url, body: body, contentType: contentType,
            retryConfig: retryConfig, idempotent: idempotent, requestOptions: requestOptions
        ) { ($0, $1) }
    }

    /// Fetches a pagination follow-up page using the same auth context and the
    /// call's cache policy. No retry, no request hooks.
    package func fetchPage(
        url: String, requestOptions: RequestOptions = .init()
    ) async throws -> (Data, HTTPURLResponse) {
        try await send(method: "GET", url: url, page: true, requestOptions: requestOptions) { ($0, $1) }
    }

    /// Sends a request through the cache and hands the response to `decode`.
    ///
    /// A body the store supplied that `decode` refuses as malformed (a
    /// `BasecampError` carrying `decodeFailure`) is a miss, never a decode
    /// error (SPEC §17): the entry is removed, and a 304-answered read is sent
    /// again once under `.networkOnly`, while a cache-only read fails with
    /// `cacheMiss`.
    ///
    /// - Parameter page: A pagination follow-up (`fetchPage`'s semantics: no
    ///   retry, no request hooks) rather than a call's own request.
    package func send<R>(
        method: String,
        url: String,
        body: Data? = nil,
        contentType: String? = nil,
        retryConfig: RetryConfig? = nil,
        idempotent: Bool = false,
        page: Bool = false,
        requestOptions: RequestOptions = .init(),
        decode: (Data, HTTPURLResponse) throws -> R
    ) async throws -> R {
        func exchange(_ options: RequestOptions) async throws -> Exchange {
            page
                ? try await pageExchange(url: url, requestOptions: options)
                : try await requestExchange(
                    method: method, url: url, body: body, contentType: contentType,
                    retryConfig: retryConfig, idempotent: idempotent, requestOptions: options)
        }

        let first = try await exchange(requestOptions)
        do {
            return try decode(first.data, first.response)
        } catch let error as BasecampError where error.decodeFailure != nil && first.storeAnswer != nil {
            let answer = first.storeAnswer!
            removeQuietly(partition: answer.partition, url: answer.url)
            switch answer.kind {
            case .cacheOnly:
                throw Self.cacheMiss(url)
            case .notModified:
                let again = try await exchange(requestOptions.with(CachePolicy.Key.self, .networkOnly))
                return try decode(again.data, again.response)
            }
        }
    }

    /// Clears this client's partition: its `cacheIdentity`, or the one its
    /// current credential derives.
    /// Counted first, so a GET already in flight stores nothing there afterwards.
    func clearCache() async throws {
        guard let store else { return }
        if let cacheIdentity {
            clearLedger.record(cacheIdentity)
            try store.clear(partition: cacheIdentity)
            return
        }
        var probe = URLRequest(url: URL(string: config.baseURL) ?? URL(fileURLWithPath: "/"))
        try await authStrategy.authenticate(&probe)
        if let partition = partition(for: probe) {
            clearLedger.record(partition)
            try store.clear(partition: partition)
        }
    }

    /// SPEC §17 "Partition": the configured identity, else `credential:` and
    /// the first 16 hex of SHA-256 of the Authorization value. Nil when there
    /// is no identity and the request carries no Authorization: with nothing
    /// to tell identities apart, the store steps aside rather than letting
    /// every credential-less client share one partition.
    private func partition(for request: URLRequest) -> String? {
        if let cacheIdentity { return cacheIdentity }
        guard let authorization = request.value(forHTTPHeaderField: "Authorization"),
              !authorization.isEmpty else { return nil }
        return "credential:" + sha256Hex(Data(authorization.utf8)).prefix(16)
    }

    /// SPEC §17 "Retries re-key": the plan for a request a retry re-signed.
    /// When the new credential derives another partition, the attempt reads
    /// its validators from, and stores into, that partition, never the first
    /// one's: the entry is re-read there and the validators set from it, or
    /// cleared. A re-signed request that derives no partition steps aside.
    /// Unchanged when the partition is (always, under a cacheIdentity).
    private func rebound(
        _ plan: CachePlan, to request: inout URLRequest, requestOptions: RequestOptions
    ) -> CachePlan {
        guard case .send(let planned, let url, _) = plan, let store else { return plan }
        let current = partition(for: request)
        guard current != planned else { return plan }
        guard let current else {
            Self.setValidators(of: nil, on: &request)
            return .bypass
        }
        let entry = requestOptions[CachePolicy.Key.self] == .networkOnly
            ? nil : readEntry(store, partition: current, url: url)
        Self.setValidators(of: entry, on: &request)
        return .send(partition: current, url: url, entry: entry)
    }

    /// SPEC §17 cache algorithm steps 1–6, run once per request after
    /// authentication and before the caller's headers are applied.
    private func planCache(
        method: String, url: String, request: inout URLRequest, requestOptions: RequestOptions
    ) throws -> CachePlan {
        let policy = requestOptions[CachePolicy.Key.self] ?? .default
        guard method.uppercased() == "GET" else { return .bypass }
        guard let store else {
            // No SDK store: the policy in HTTP's terms, set before the
            // caller's headers so a caller Cache-Control replaces it.
            if let directive = policy.directive {
                request.setValue(directive, forHTTPHeaderField: "Cache-Control")
            }
            return .bypass
        }
        // A caller If-None-Match or If-Modified-Since is its own conditional
        // GET: the store is neither read nor written (SPEC §13, §17 step 3). Not under
        // cacheOnly, which never sends: it is answered from the store or
        // fails cache_miss, whatever the caller's headers say.
        if requestOptions.hasConditionalHeader && policy != .cacheOnly { return .bypass }
        guard let partition = partition(for: request) else {
            // Nothing tells identities apart, so the store is never read; a
            // cache-only read still sends nothing.
            if policy == .cacheOnly { throw Self.cacheMiss(url) }
            return .bypass
        }

        switch policy {
        case .cacheOnly:
            // A configure may sign the call as someone else, and a cache-only
            // read runs none: only a named identity binds the partition without it.
            if requestOptions.configure != nil && cacheIdentity == nil { throw Self.cacheMiss(url) }
            return .answered(try answerFromStore(store, partition: partition, url: url))
        case .networkOnly:
            return .send(partition: partition, url: url, entry: nil)
        case .default:
            let entry = readEntry(store, partition: partition, url: url)
            Self.setValidators(of: entry, on: &request)
            return .send(partition: partition, url: url, entry: entry)
        }
    }

    /// A cache-only answer: the stored entry, or cache_miss. Sends nothing.
    private func answerFromStore(_ store: any ResponseCache, partition: String, url: String) throws -> Exchange {
        guard let entry = readEntry(store, partition: partition, url: url) else { throw Self.cacheMiss(url) }
        return Exchange(
            data: entry.body,
            response: Self.synthesizedResponse(url: url, headers: entry.headers),
            storeAnswer: StoreAnswer(partition: partition, url: url, kind: .cacheOnly))
    }

    /// SPEC §17 "Offline reads": under a cacheIdentity the partition needs no
    /// credential, so a cache-only GET is answered, or misses, before the auth
    /// strategy runs. An offline app with an expired token and a refreshing
    /// provider still reads what it stored. Nil where that does not apply.
    private func offlineAnswer(method: String, url: String, requestOptions: RequestOptions) throws -> Exchange? {
        guard let store, let cacheIdentity, method.uppercased() == "GET",
              requestOptions[CachePolicy.Key.self] == .cacheOnly
        else { return nil }
        return try answerFromStore(store, partition: cacheIdentity, url: url)
    }

    /// Sets the entry's validators on the request, or clears them.
    private static func setValidators(of entry: CachedResponse?, on request: inout URLRequest) {
        request.setValue(entry?.etag, forHTTPHeaderField: "If-None-Match")
        request.setValue(entry?.lastModified, forHTTPHeaderField: "If-Modified-Since")
    }

    /// SPEC §17 step 3: the plan is for a GET of this URL signed with this
    /// Authorization and carrying the store's validators. An attempt
    /// `configure` sends as anything else (another URL, path or query;
    /// another method; an Authorization it swapped, added or removed; a
    /// validator of its own) is not the read the plan was made for. It carries none of
    /// the store's validators, a 304 to it is returned as the wire gave it,
    /// and its response is neither stored nor removes an entry. Otherwise the
    /// plan stands. A validator `configure` set to another value is its own.
    /// The headers a cached GET is planned on: its credential and its validators.
    private static let plannedHeaders = ["Authorization", "If-None-Match", "If-Modified-Since"]

    private static func detached(
        _ plan: CachePlan, sending outgoing: inout URLRequest, plannedFor request: URLRequest
    ) -> CachePlan {
        guard case .send(_, _, let entry) = plan,
              outgoing.url?.absoluteString != request.url?.absoluteString
                || (outgoing.httpMethod ?? "GET").uppercased() != "GET"
                || plannedHeaders.contains(where: {
                    outgoing.value(forHTTPHeaderField: $0) != request.value(forHTTPHeaderField: $0)
                })
        else { return plan }
        if let etag = entry?.etag, outgoing.value(forHTTPHeaderField: "If-None-Match") == etag {
            outgoing.setValue(nil, forHTTPHeaderField: "If-None-Match")
        }
        if let lastModified = entry?.lastModified,
           outgoing.value(forHTTPHeaderField: "If-Modified-Since") == lastModified {
            outgoing.setValue(nil, forHTTPHeaderField: "If-Modified-Since")
        }
        return .bypass
    }

    /// Vary fields the key already separates: the SDK's fixed Accept, the
    /// transport's Accept-Encoding, the partition's credential.
    private static let keyedVary: Set<String> = ["accept", "accept-encoding", "authorization"]

    /// SPEC §17 step 8: whether a response may be stored. Not when it says
    /// `no-store`, nor when it varies on a request header the
    /// (partition, url) key cannot tell apart.
    private static func storable(_ response: HTTPURLResponse) -> Bool {
        let directives = (response.value(forHTTPHeaderField: "Cache-Control") ?? "").split(separator: ",")
            .map { $0.split(separator: "=", maxSplits: 1).first.map(String.init) ?? "" }
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        if directives.contains("no-store") { return false }
        let vary = (response.value(forHTTPHeaderField: "Vary") ?? "").split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .filter { !$0.isEmpty }
        return vary.allSatisfy { keyedVary.contains($0) }
    }

    /// Whether a 304 to this plan is answered from its entry.
    private static func answersNotModified(_ plan: CachePlan) -> Bool {
        if case .send(_, _, let entry) = plan { entry != nil } else { false }
    }

    /// SPEC §17 cache algorithm steps 8–9: answer a 304 from the entry, store
    /// or drop what came back.
    /// `startedAt` is the clear count when the request began: an answer whose
    /// partition was cleared since is not stored.
    private func finishCache(_ plan: CachePlan, data: Data, response: HTTPURLResponse, startedAt: Int) -> Exchange {
        let recorder = CacheRecorder.current.get()
        guard case .send(let partition, let url, let entry) = plan, let store else {
            recorder?.record(notModified: false)
            return Exchange(data: data, response: response, storeAnswer: nil)
        }

        let status = response.statusCode
        if status == 304, let entry {
            var headers = entry.headers
            for (name, value) in CachedResponse.storedHeaders(of: response) {
                headers[name] = value
            }
            let refreshed = CachedResponse(
                etag: response.value(forHTTPHeaderField: "ETag") ?? entry.etag,
                lastModified: response.value(forHTTPHeaderField: "Last-Modified") ?? entry.lastModified,
                body: entry.body,
                headers: headers)
            // A 304 that says no-store (or varies past the key) keeps nothing.
            if Self.storable(response) {
                storeAnswer(store, partition: partition, url: url, response: refreshed, startedAt: startedAt)
            } else {
                removeQuietly(partition: partition, url: url)
            }
            recorder?.record(notModified: true)
            return Exchange(
                data: entry.body,
                response: Self.synthesizedResponse(url: url, headers: headers),
                storeAnswer: StoreAnswer(partition: partition, url: url, kind: .notModified))
        }

        recorder?.record(notModified: false)
        switch status {
        case 200..<300:
            let etag = response.value(forHTTPHeaderField: "ETag")
            let lastModified = response.value(forHTTPHeaderField: "Last-Modified")
            if (etag != nil || lastModified != nil) && Self.storable(response) {
                storeAnswer(store, partition: partition, url: url, response: CachedResponse(
                    etag: etag, lastModified: lastModified, body: data,
                    headers: CachedResponse.storedHeaders(of: response)), startedAt: startedAt)
            } else {
                // Its old validator is stale, or it may not be kept.
                removeQuietly(partition: partition, url: url)
            }
        case 401, 403, 404, 410:
            removeQuietly(partition: partition, url: url)
        default:
            // 429, 5xx: the entry stays, so a caller can keep showing it.
            break
        }
        return Exchange(data: data, response: response, storeAnswer: nil)
    }

    /// A store read that never fails the call: a throw, or an entry with
    /// neither validator, is a miss and the entry is removed.
    private func readEntry(_ store: any ResponseCache, partition: String, url: String) -> CachedResponse? {
        let entry: CachedResponse?
        do {
            entry = try store.get(partition: partition, url: url)
        } catch {
            try? store.remove(partition: partition, url: url)
            return nil
        }
        guard let entry else { return nil }
        guard entry.etag != nil || entry.lastModified != nil else {
            try? store.remove(partition: partition, url: url)
            return nil
        }
        return entry
    }

    /// Stores an answer for a GET that began at `startedAt`, unless its
    /// partition was cleared since; a clear that ran while the write was in
    /// flight takes the write back.
    private func storeAnswer(
        _ store: any ResponseCache, partition: String, url: String, response: CachedResponse, startedAt: Int
    ) {
        guard !clearLedger.cleared(partition, since: startedAt) else { return }
        try? store.set(partition: partition, url: url, response: response)
        if clearLedger.cleared(partition, since: startedAt) { removeQuietly(partition: partition, url: url) }
    }

    private func removeQuietly(partition: String, url: String) {
        try? store?.remove(partition: partition, url: url)
    }

    /// A 200 carrying the stored headers, at the URL the request went to, so a
    /// walk resolves the stored `Link` exactly as it did the first time.
    private static func synthesizedResponse(url: String, headers: [String: String]) -> HTTPURLResponse {
        HTTPURLResponse(
            url: URL(string: url) ?? URL(fileURLWithPath: "/"),
            statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!
    }

    private static func cacheMiss(_ url: String) -> BasecampError {
        .cacheMiss(message: "Nothing is cached for this request and the cache policy is cacheOnly")
    }

    /// One call's own request: auth, cache, retry, hooks.
    private func requestExchange(
        method: String,
        url: String,
        body: Data?,
        contentType: String?,
        retryConfig: RetryConfig?,
        idempotent: Bool,
        requestOptions: RequestOptions
    ) async throws -> Exchange {
        // SPEC §13: refused caller headers are a usage error before anything
        // is sent. Validated once here; the pages of a walk reuse the verdict.
        try requestOptions.validate()

        let effectiveConfig = retryConfig ?? .default

        guard let requestURL = URL(string: url) else {
            throw BasecampError.usage(message: "Invalid URL: \(url)", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        request.timeoutInterval = config.timeoutInterval

        // Set auth and standard headers
        try assertSameOrigin(url)
        if let answer = try offlineAnswer(method: method, url: url, requestOptions: requestOptions) {
            return answer
        }
        try await authStrategy.authenticate(&request)
        request.setValue(config.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if body != nil {
            request.setValue(contentType ?? "application/json", forHTTPHeaderField: "Content-Type")
        }
        request.httpBody = body

        // Response cache (SPEC §17): validators, or a cache-only answer that
        // sends nothing and so fires no request hooks.
        let startedAt = clearLedger.count
        var plan = try planCache(method: method, url: url, request: &request, requestOptions: requestOptions)
        if case .answered(let exchange) = plan { return exchange }

        // Retry loop — gated on operation idempotency (SPEC §7). An operation is
        // retry-eligible iff its method is naturally idempotent OR the operation
        // is explicitly marked idempotent. Allowlisting the naturally-idempotent
        // methods (rather than excluding POST) keeps PATCH/OPTIONS and any future
        // method fail-closed. This single gate covers both retry paths below: the
        // status retry and the network-error retry key off `attempt < maxAttempts`.
        let retryable = Self.retryableMethods.contains(method.uppercased()) || idempotent
        let maxAttempts = max((config.enableRetry && retryable) ? effectiveConfig.maxAttempts : 1, 1)

        /// Outcome of a single attempt. Computed inside the do/catch below —
        /// which covers only the transport call and response classification —
        /// and acted on at the loop tail, so retry side effects (onRetry,
        /// backoff sleep, reauth) never run inside a catch clause.
        enum AttemptDirective {
            case done(Data, HTTPURLResponse)
            case retry(error: any Error, delaySeconds: TimeInterval)
            case fail(any Error)
        }

        for attempt in 1...maxAttempts {
            let info = RequestInfo(method: method, url: url, attempt: attempt)

            // SPEC §13 order: the SDK's request (re-authenticated on a retry),
            // then the caller's headers, then configure — rebuilt from the
            // SDK's copy on every attempt, so configure always sees the SDK's
            // last word and never its own previous edit. Applied before the
            // start hook and outside the do/catch below: a configure that moved
            // the origin is a usage error, not a transport failure to retry,
            // and no attempt was started.
            var outgoing = try requestOptions.applied(to: request)
            // SPEC §17 step 3: configure runs per attempt, so the cache plan is
            // judged per attempt too.
            let attemptPlan = Self.detached(plan, sending: &outgoing, plannedFor: request)

            // Notify hooks
            safeInvokeHooks { $0.onRequestStart(info) }

            let startTime = CFAbsoluteTimeGetCurrent()
            let directive: AttemptDirective

            do {
                let (data, response) = try await transport.data(
                    for: outgoing, requestOptions: requestOptions)

                guard let httpResponse = response as? HTTPURLResponse else {
                    throw InvalidResponseTypeError()
                }

                let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)

                // A 304 the store answers reports as the 200 the caller sees,
                // from cache; finishCache below builds that 200 from the entry.
                if httpResponse.statusCode == 304, Self.answersNotModified(attemptPlan) {
                    safeInvokeHooks {
                        $0.onRequestEnd(info, result: RequestResult(
                            statusCode: 200, durationMs: durationMs, fromCache: true))
                    }
                    directive = .done(data, httpResponse)
                } else {
                    safeInvokeHooks {
                        $0.onRequestEnd(info, result: RequestResult(
                            statusCode: httpResponse.statusCode, durationMs: durationMs))
                    }

                    // Check if we should retry
                    let statusCode = httpResponse.statusCode
                    if effectiveConfig.retryOn.contains(statusCode), attempt < maxAttempts {
                        // Parsed once: the same value governs the sleep and
                        // rides on the error onRetry receives (SPEC §7 step 3i).
                        let retryAfter = BasecampError.parseRetryAfter(
                            httpResponse.value(forHTTPHeaderField: "Retry-After"))
                        let delaySeconds = calculateDelay(
                            attempt: attempt,
                            baseDelayMs: effectiveConfig.baseDelayMs,
                            backoff: effectiveConfig.backoff,
                            retryAfter: retryAfter
                        )
                        let error = BasecampError.fromHTTPResponse(
                            status: statusCode, data: data,
                            headers: httpResponse.allHeaderFields as? [String: String] ?? [:],
                            requestId: httpResponse.value(forHTTPHeaderField: "X-Request-Id"),
                            retryAfter: retryAfter
                        )
                        directive = .retry(error: error, delaySeconds: delaySeconds)
                    } else {
                        directive = .done(data, httpResponse)
                    }
                }
            } catch is InvalidResponseTypeError {
                // A deterministic programming error, not a transport blip:
                // terminal on sight, with no request-end event, exactly as it
                // behaved when the guard raised BasecampError.network directly.
                directive = .fail(Self.invalidResponseType)
            } catch let error as BasecampError where !Self.isTransportNetworkFailure(error) {
                // A non-network BasecampError thrown by the transport is its
                // own final verdict: rethrown untouched, with no request-end
                // event.
                directive = .fail(error)
            } catch {
                // Network-level error — a raw transport failure, or a Transport
                // that reports connectivity failure as BasecampError.network
                // (#567). Both mean the same thing, so both retry. Projected
                // once, before anything renders it (SPEC §9): the retry hook,
                // the cause chain and a propagated cancellation all see the
                // same URL-free shape.
                let error = Self.projectedTransportError(error)
                let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
                safeInvokeHooks {
                    $0.onRequestEnd(info, result: RequestResult(statusCode: 0, durationMs: durationMs))
                }

                if Self.isCancellation(error) {
                    // Cooperative cancellation is terminal, not a transport
                    // blip: retrying would announce and start an attempt the
                    // caller has already abandoned. It propagates unwrapped,
                    // and the attempt is finalized above so start/end stay
                    // paired.
                    directive = .fail(error)
                } else if attempt < maxAttempts {
                    let delaySeconds = calculateDelay(
                        attempt: attempt,
                        baseDelayMs: effectiveConfig.baseDelayMs,
                        backoff: effectiveConfig.backoff,
                        retryAfter: nil
                    )
                    directive = .retry(error: error, delaySeconds: delaySeconds)
                } else {
                    // A transport that already speaks BasecampError keeps its
                    // own message; wrapping it in a second, vaguer .network
                    // would discard the only diagnostic the caller has.
                    directive = .fail(
                        error as? BasecampError
                            ?? BasecampError.network(message: "Network error", cause: error))
                }
            }

            // Loop tail — SPEC §7 steps 3.j (on_retry), 3.k (sleep), 3.l (refresh
            // auth), shared by the status and network retry paths. These run
            // outside any catch, so a CancellationError from the backoff sleep or
            // an error from re-authentication propagates raw — no phantom request
            // events for an attempt that already ended, no wrapping.
            switch directive {
            case .done(let data, let response):
                return finishCache(attemptPlan, data: data, response: response, startedAt: startedAt)
            case .fail(let error):
                throw error
            case .retry(let error, let delaySeconds):
                safeInvokeHooks { $0.onRetry(info, attempt: attempt + 1, error: error, delaySeconds: delaySeconds) }

                try await Task.sleep(nanoseconds: Self.sleepNanoseconds(delaySeconds))

                // Re-authenticate for retry (e.g. refresh expired token), and
                // re-key the cache plan to the credential it signed with.
                try await authStrategy.authenticate(&request)
                plan = rebound(plan, to: &request, requestOptions: requestOptions)
            }
        }

        // Should not reach here, but just in case
        throw BasecampError.network(message: "Request failed after \(maxAttempts) attempts", cause: nil)
    }

    /// A pagination follow-up page: same auth context, same cache policy, no
    /// retry and no request hooks.
    private func pageExchange(url: String, requestOptions: RequestOptions) async throws -> Exchange {
        guard let requestURL = URL(string: url) else {
            throw BasecampError.usage(message: "Invalid pagination URL: \(url)", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.timeoutInterval = config.timeoutInterval

        try assertSameOrigin(url)
        if let answer = try offlineAnswer(method: "GET", url: url, requestOptions: requestOptions) {
            return answer
        }
        try await authStrategy.authenticate(&request)
        request.setValue(config.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        // Every page goes through the cache (SPEC §17): a 304 restores the
        // stored Link and X-Total-Count, so a revalidated walk still walks.
        let startedAt = clearLedger.count
        let plan = try planCache(method: "GET", url: url, request: &request, requestOptions: requestOptions)
        if case .answered(let exchange) = plan { return exchange }

        // Outside the do/catch: a configure that moved the origin is a usage
        // error, thrown before the page is sent, not a transport failure.
        var outgoing = try requestOptions.applied(to: request)
        let pagePlan = Self.detached(plan, sending: &outgoing, plannedFor: request)

        let data: Data
        let response: URLResponse
        do {
            // The page is the SDK's request, not the caller's, but it is part
            // of the same call: same caller headers, same configure, same
            // options at the transport (SPEC §13 propagation 3). Validated by
            // performRequest before the first page was sent.
            (data, response) = try await transport.data(
                for: outgoing, requestOptions: requestOptions)
        } catch {
            // A follow-up page's URL carries the server's query; the failure
            // propagates as the caller has always seen it, projected (SPEC §9).
            throw Self.projectedTransportError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            // Neither of these two helpers retries, so the guard can surface
            // the caller-facing error directly. Routed through the shared
            // constant so the message stays defined in exactly one place.
            throw Self.invalidResponseType
        }

        return finishCache(pagePlan, data: data, response: httpResponse, startedAt: startedAt)
    }

    /// Authenticated GET without redirect following, under the SPEC §14 hop-1
    /// retry policy. Fires request hooks. Used by downloadURL for the first hop.
    ///
    /// The policy is fixed and passed here directly rather than looked up by
    /// operation: `DownloadURL` is deliberately absent from
    /// `behavior-model.json`, so there is no per-operation `RetryConfig` to
    /// resolve and no public numeric knob for the attempt count. Disabling
    /// retry collapses the hop to exactly one attempt.
    package func performDownloadRequest(url: String) async throws -> (Data, HTTPURLResponse) {
        guard let requestURL = URL(string: url) else {
            // SPEC §9: this URL can carry a signed credential — render its
            // origin alone, projected from a parse, or the fixed token.
            throw BasecampError.usage(message: "Invalid URL: \(Self.urlOriginForDisplay(url))", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.timeoutInterval = config.timeoutInterval

        // Attempt 1's auth runs here, outside the loop, matching performRequest:
        // a failing strategy surfaces raw, before any request hook fires.
        try await authStrategy.authenticate(&request)
        request.setValue(config.userAgent, forHTTPHeaderField: "User-Agent")

        let maxAttempts = config.enableRetry ? Self.downloadMaxAttempts : 1

        // Hooks render this flow's URL as origin+path only (SPEC §9): the
        // caller's URL can smuggle a signed query through the rewrite into
        // hop 1. The wire request keeps the query; only the rendering is
        // projected.
        let hookURL = Self.stripQueryAndFragment(url)

        /// Outcome of a single attempt, computed inside the do/catch and acted
        /// on at the loop tail — the same directive shape performRequest uses,
        /// so retry side effects never run inside a catch clause.
        enum AttemptDirective {
            case done(Data, HTTPURLResponse)
            case retry(error: any Error, delaySeconds: TimeInterval)
            case fail(any Error)
        }

        for attempt in 1...maxAttempts {
            let info = RequestInfo(method: "GET", url: hookURL, attempt: attempt)
            safeInvokeHooks { $0.onRequestStart(info) }

            let startTime = CFAbsoluteTimeGetCurrent()
            let directive: AttemptDirective

            do {
                let (data, response) = try await transport.dataNoRedirect(for: request)

                guard let httpResponse = response as? HTTPURLResponse else {
                    throw InvalidResponseTypeError()
                }

                let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
                safeInvokeHooks {
                    $0.onRequestEnd(info, result: RequestResult(
                        statusCode: httpResponse.statusCode, durationMs: durationMs))
                }

                let statusCode = httpResponse.statusCode
                if Self.downloadRetryOn.contains(statusCode), attempt < maxAttempts {
                    let retryAfter = BasecampError.parseRetryAfter(
                        httpResponse.value(forHTTPHeaderField: "Retry-After"))
                    let delaySeconds = calculateDelay(
                        attempt: attempt,
                        baseDelayMs: Self.defaultBaseDelayMs,
                        backoff: .exponential,
                        retryAfter: retryAfter
                    )
                    let error = BasecampError.fromHTTPResponse(
                        status: statusCode, data: data,
                        headers: httpResponse.allHeaderFields as? [String: String] ?? [:],
                        requestId: httpResponse.value(forHTTPHeaderField: "X-Request-Id"),
                        retryAfter: retryAfter
                    )
                    directive = .retry(error: error, delaySeconds: delaySeconds)
                } else {
                    directive = .done(data, httpResponse)
                }
            } catch is InvalidResponseTypeError {
                directive = .fail(Self.invalidResponseType)
            } catch let error as BasecampError where !Self.isTransportNetworkFailure(error) {
                directive = .fail(error)
            } catch {
                // Both loops classify identically (#567): a transport-thrown
                // BasecampError.network is a connectivity failure and retries,
                // the same as a raw URLError would. Splitting the two loops
                // here would be worse than the gap it closes.
                let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
                safeInvokeHooks {
                    $0.onRequestEnd(info, result: RequestResult(statusCode: 0, durationMs: durationMs))
                }

                if let sentinel = Self.projectedDownloadCause(error) {
                    // Cooperative cancellation is terminal, not a transport
                    // blip: retrying would announce and start an attempt the
                    // caller has already abandoned. It propagates unwrapped —
                    // as a FRESH instance of its own shape, since a
                    // URLError(.cancelled) from URLSession carries the failing
                    // URL in its userInfo (SPEC §9) — and the attempt is
                    // finalized above so start/end stay paired.
                    directive = .fail(sentinel)
                } else if attempt < maxAttempts {
                    let delaySeconds = calculateDelay(
                        attempt: attempt,
                        baseDelayMs: Self.defaultBaseDelayMs,
                        backoff: .exponential,
                        retryAfter: nil
                    )
                    // SPEC §9: the transport error renders the hop-1 URL (and
                    // any signed query smuggled into it), so onRetry receives
                    // the projection, not the raw error.
                    directive = .retry(
                        error: Self.projectedDownloadError(error, message: "Network error"),
                        delaySeconds: delaySeconds)
                } else {
                    // Same projection for the caller.
                    directive = .fail(Self.projectedDownloadError(error, message: "Network error"))
                }
            }

            // Loop tail, outside any catch: a CancellationError from the backoff
            // sleep or an error from re-authentication propagates raw — no
            // phantom request events for an attempt that already ended.
            switch directive {
            case .done(let data, let response):
                return (data, response)
            case .fail(let error):
                throw error
            case .retry(let error, let delaySeconds):
                safeInvokeHooks { $0.onRetry(info, attempt: attempt + 1, error: error, delaySeconds: delaySeconds) }

                try await Task.sleep(nanoseconds: Self.sleepNanoseconds(delaySeconds))

                // Re-authenticate every attempt so a rotated token is picked up.
                try await authStrategy.authenticate(&request)
            }
        }

        throw BasecampError.network(message: "Download failed after \(maxAttempts) attempts", cause: nil)
    }

    /// Unauthenticated GET via bare transport. No hooks, and no redirect
    /// following: the signed URL is the one destination the API host named,
    /// and a redirect from it is handed back for `downloadURL` to refuse (SPEC §14
    /// "Hop-2 Redirect Policy"). Used by downloadURL for the signed-URL hop.
    package func fetchSignedDownload(url: String) async throws -> (Data, HTTPURLResponse) {
        guard let requestURL = URL(string: url) else {
            // SPEC §9: the signed URL is a credential — render its origin
            // alone, projected from a parse, or the fixed token.
            throw BasecampError.usage(message: "Invalid URL: \(Self.urlOriginForDisplay(url))", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.timeoutInterval = config.timeoutInterval

        do {
            // The no-redirect entry point, as on hop 1. `data(for:)` would follow
            // wherever the storage host pointed — stripping credentials on a
            // cross-origin hop, but still delivering the final body as if it
            // were the requested file (#805).
            let (data, response) = try await transport.dataNoRedirect(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                // Neither of these two helpers retries, so the guard can surface
                // the caller-facing error directly. Routed through the shared
                // constant so the message stays defined in exactly one place.
                throw Self.invalidResponseType
            }

            return (data, httpResponse)
        } catch let error as BasecampError {
            // A transport speaking .network is projected like a raw failure —
            // its message and cause can both carry the signed URL (SPEC §9);
            // any other BasecampError is the transport's own verdict, rethrown.
            if case .network = error { throw Self.projectedDownloadError(error, message: "Download failed") }
            throw error
        } catch {
            // SPEC §9: the transport error renders the signed URL, so it is
            // not chained raw — only its cancellation meaning is projected,
            // as a fresh, URL-free instance `isCancellation` still matches.
            throw Self.projectedDownloadError(error, message: "Download failed")
        }
    }

    // MARK: - Private

    /// Attach-point backstop: refuse to attach credentials to a foreign origin.
    /// Localhost is carved out for dev/test.
    private func assertSameOrigin(_ url: String) throws {
        if isLocalhost(url) || isSameOrigin(url, config.baseURL) {
            return
        }
        throw BasecampError.usage(
            message: "Refusing to send credentials to a different origin than the configured base URL: \(BasecampError.truncate(url))",
            hint: nil
        )
    }

    private func calculateDelay(
        attempt: Int,
        baseDelayMs: UInt64,
        backoff: RetryBackoff,
        retryAfter: Int?
    ) -> TimeInterval {
        // A parsed Retry-After replaces the backoff at EVERY status this is
        // reached for — the caller already passed the declared retry set, and
        // SPEC §6 "Retry-After Honouring" derives honouring from retry
        // eligibility, not from a status list. A `statusCode == 429` gate here
        // left a 503 carrying `Retry-After: 120` backing off ~1s. The caller
        // parses, once, so the error it builds carries this same value.
        if let retryAfter {
            return TimeInterval(retryAfter)
        }

        let base = Self.backoffDelayMs(baseDelayMs: baseDelayMs, backoff: backoff, attempt: attempt)

        // Add jitter (0-100ms)
        let jitter = UInt64.random(in: 0...Self.maxJitterMs)
        return TimeInterval(base + jitter) / 1000.0
    }

    /// The backoff term in milliseconds for a 1-based attempt, saturating at
    /// ``maxBackoffDelayMs`` (SPEC §7, "Backoff Ceiling").
    ///
    /// The clamp is load-bearing rather than defensive, and Swift's failure
    /// without it is the worst of the six SDKs: `baseDelayMs * (1 << ...)`
    /// **traps**. `<<` on an unsigned integer is a smart shift, so an
    /// over-shift silently yields `0` — the tight retry loop against a server
    /// already answering 429/503 — but at `1 << 63` the multiply overflows
    /// `UInt64` and the process dies. `UInt64(attempt - 1)` traps on a
    /// negative operand for the same reason, so the exponent is floored, not
    /// converted.
    ///
    /// The multiplier is compared against `maxBackoffDelayMs / baseDelayMs`
    /// before multiplying, so no intermediate can leave `UInt64` range.
    static func backoffDelayMs(baseDelayMs: UInt64, backoff: RetryBackoff, attempt: Int) -> UInt64 {
        guard baseDelayMs > 0 else { return 0 }

        let multiplier: UInt64
        switch backoff {
        case .exponential:
            // 63 is the first shift that sets the sign bit's worth of
            // magnitude; at or past it the ceiling is reached regardless.
            let exponent = max(attempt - 1, 0)
            guard exponent < 63 else { return maxBackoffDelayMs }
            multiplier = 1 << UInt64(exponent)
        case .linear:
            multiplier = UInt64(max(attempt, 1))
        case .constant:
            multiplier = 1
        }

        guard multiplier <= maxBackoffDelayMs / baseDelayMs else { return maxBackoffDelayMs }
        return baseDelayMs * multiplier
    }

    private func safeInvokeHooks(_ invoke: (any BasecampHooks) -> Void) {
        invoke(hooks)
    }
}

// MARK: - Retry Configuration

/// Per-operation retry configuration, sourced from behavior-model.json.
public struct RetryConfig: Sendable {
    /// Maximum number of attempts (including the initial request).
    public let maxAttempts: Int
    /// Base delay in milliseconds between retries.
    public let baseDelayMs: UInt64
    /// Backoff strategy.
    public let backoff: RetryBackoff
    /// HTTP status codes that trigger a retry.
    public let retryOn: Set<Int>

    public init(maxAttempts: Int, baseDelayMs: UInt64, backoff: RetryBackoff, retryOn: Set<Int>) {
        self.maxAttempts = maxAttempts
        self.baseDelayMs = baseDelayMs
        self.backoff = backoff
        self.retryOn = retryOn
    }

    /// Default retry configuration: 3 attempts, exponential backoff, retry on 429/503.
    public static let `default` = RetryConfig(
        maxAttempts: 3,
        baseDelayMs: 1_000,
        backoff: .exponential,
        retryOn: [429, 503]
    )
}

/// Backoff strategy for retries.
public enum RetryBackoff: String, Sendable {
    case exponential
    case linear
    case constant
}

/// SPEC §17 "Clearing": how many clears a client has run, and the count at
/// each partition's last one. A GET that began before its partition was
/// cleared stores nothing, even when its response lands after the clear.
private final class ClearLedger: @unchecked Sendable {
    private let lock = NSLock()
    // Serialized by `lock`.
    private var clears = 0
    private var clearedAt: [String: Int] = [:]

    var count: Int {
        lock.lock(); defer { lock.unlock() }
        return clears
    }

    func record(_ partition: String) {
        lock.lock(); defer { lock.unlock() }
        clears += 1
        clearedAt[partition] = clears
    }

    func cleared(_ partition: String, since startedAt: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return (clearedAt[partition] ?? 0) > startedAt
    }
}
