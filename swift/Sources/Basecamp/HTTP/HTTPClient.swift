import Foundation

/// Internal HTTP client that wraps a `Transport` with authentication,
/// retry with exponential backoff, ETag caching, and hooks lifecycle.
///
/// This is the workhorse of the SDK. It handles the full request lifecycle:
/// 1. Token injection (Bearer auth + User-Agent)
/// 2. Hooks notifications (request start/end)
/// 3. ETag cache check/store
/// 4. Retry with exponential backoff + jitter on 429/503
package final class HTTPClient: Sendable {
    private let transport: any Transport
    private let authStrategy: any AuthStrategy
    private let config: BasecampConfig

    /// The configured request timeout, for requests built outside the send loop.
    var timeoutInterval: TimeInterval { config.timeoutInterval }
    private let hooks: any BasecampHooks
    private let cache: ETagCache?

    /// The app's executor (SPEC §13 "Request Executor"), when the client was
    /// built on one. Every API request then goes through it, and this
    /// client's own auth, retry and cache step aside; only the unauthenticated
    /// download hop 2 still uses `transport`, through its
    /// `signedDownloadTransport`.
    package let appExecutor: (any RequestExecutor)?

    /// The client's read-your-writes tokens (SPEC §13 "Read-Your-Writes
    /// Tokens"), shared by its account clients. Filled and read above the
    /// executor, in `makeRequest` and `send`; the default stack beneath never
    /// touches them, so a wrapped `DefaultExecutor` sees them as headers.
    package let freshAfter = FreshAfterJar()

    /// What the client knows of its API origin's support for
    /// `Idempotency-Key` (SPEC §13 "Idempotency Keys"), shared by its account
    /// clients and read at each retry decision of a keyed create (§7 Gate 2).
    package let idempotencySupport = IdempotencySupport()

    /// The API origin's base URL: the one origin tokens go to and are read
    /// from (SPEC §13 "Read-Your-Writes Tokens").
    var apiBaseURL: String { config.baseURL }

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

    /// Download hop 1's retry policy, as an `ExecutorRequest` reports it.
    static var downloadRetryPolicy: RetryConfig {
        RetryConfig(
            maxAttempts: downloadMaxAttempts, baseDelayMs: defaultBaseDelayMs,
            backoff: .exponential, retryOn: downloadRetryOn)
    }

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
    static func isCancellation(_ error: any Error) -> Bool {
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
    static func projectedDownloadError(_ error: any Error, message: String) -> BasecampError {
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
    package static func urlOriginForDisplay(_ url: String) -> String {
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
    static func sleepNanoseconds(_ seconds: TimeInterval) -> UInt64 {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        return UInt64(min(seconds, Double(BasecampError.maxRetryAfterSeconds)) * 1_000_000_000)
    }

    package init(
        transport: any Transport,
        authStrategy: any AuthStrategy,
        config: BasecampConfig,
        hooks: any BasecampHooks,
        cache: ETagCache?,
        appExecutor: (any RequestExecutor)? = nil
    ) {
        self.transport = transport
        self.authStrategy = authStrategy
        self.config = config
        self.hooks = hooks
        self.cache = cache
        self.appExecutor = appExecutor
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
        requestOptions: RequestOptions = .init(),
        additionalHeaders: [String: String] = [:],
        requestBody: RequestBody? = nil,
        keyedCreate: Bool = false,
        liveTokens: ExecutorRequest.LiveTokens? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        // SPEC §13: refused caller headers are a usage error before anything
        // is sent. Validated once here; the pages of a walk reuse the verdict.
        try requestOptions.validate()
        // The ETag store takes part only in a plain call (SPEC §13): with
        // configure, a caller header or a conditional header it adds nothing,
        // answers nothing and stores nothing.
        let storeApplies = Self.storeApplies(requestOptions, additionalHeaders)

        let effectiveConfig = retryConfig ?? .default

        guard let requestURL = URL(string: url) else {
            throw BasecampError.usage(message: "Invalid URL: \(url)", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        request.timeoutInterval = config.timeoutInterval

        // Set auth and standard headers. What the strategy sets is recorded on
        // the request, so a cross-origin redirect drops exactly those headers.
        try assertSameOrigin(url)
        _ = try await Self.authenticateRecording(authStrategy, &request)

        // The ETag cache is a store (SPEC §13 "Cache Policy and Reactive
        // Reads"), keyed by URL and the identity just authenticated. With
        // one, a cacheOnly GET never reaches the network: it is answered from
        // the store, or is a cache miss — always a miss when the store steps
        // aside for this call.
        let isGET = method.uppercased() == "GET"
        let usesStore = isGET && storeApplies && cache != nil
        if isGET, cache != nil, requestOptions[CachePolicy.Key.self] == .cacheOnly {
            return try cacheOnlyAnswer(usesStore: usesStore, url: url, request: request, requestOptions: requestOptions)
        }
        request.setValue(config.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if body != nil {
            request.setValue(contentType ?? "application/json", forHTTPHeaderField: "Content-Type")
        }
        request.httpBody = body
        if let requestBody {
            // A file or stream body, sent by the transport's body entry point
            // (opened once per attempt), never read into memory here.
            request.setValue(requestBody.contentType, forHTTPHeaderField: "Content-Type")
            if let length = requestBody.length {
                request.setValue(String(length), forHTTPHeaderField: "Content-Length")
            }
        }
        Self.applyCachePolicy(method: method, requestOptions: requestOptions, to: &request)
        Self.setHeaders(additionalHeaders, on: &request)

        // ETag cache: add If-None-Match for GET requests. Only a request the
        // SDK itself put a validator on may have its 304 answered from the
        // store: a 304 to anything else (a PUT, the caller's own conditional
        // GET) is that response, not a cached success.
        // The entry whose validator was sent is captured with it, and a 304
        // is answered from that entry, never from a second lookup that could
        // find another response stored in between.
        var storeKey: String?
        var validated: ETagCache.Entry?
        // Re-run after a retry's re-authentication: a refreshed credential is
        // a different key, so the validator follows it.
        func applyValidator(_ request: inout URLRequest) {
            guard usesStore, let cache else { return }
            Self.bypassURLCache(&request)
            let key = Self.storeKey(url, request)
            storeKey = key
            validated = cache.entry(for: key)
            request.setValue(validated?.etag, forHTTPHeaderField: "If-None-Match")
        }
        applyValidator(&request)

        // Retry loop — gated on operation idempotency (SPEC §7). An operation is
        // retry-eligible iff its method is naturally idempotent OR the operation
        // is explicitly marked idempotent. Allowlisting the naturally-idempotent
        // methods (rather than excluding POST) keeps PATCH/OPTIONS and any future
        // method fail-closed. This single gate covers both retry paths below: the
        // status retry and the network-error retry key off `attempt < maxAttempts`.
        //
        // A keyed create (SPEC §13 "Idempotency Keys") is the one call whose
        // eligibility can change mid-call: it is retry-eligible while its
        // origin honours keys, read at each decision below, under the
        // operation's declared block. While the origin's support is unknown,
        // a lost response (never a status) sends one probe.
        //
        // `idempotent` is the operation's declared idempotency alone: a keyed
        // create's learned support is never folded into it (`perform`), so a
        // response that withdraws support mid-call stops the next retry.
        //
        // Every attempt carries the key the SDK built: `configure` may not
        // add, remove or change it (SPEC §13 "Idempotency Keys"), refused by
        // `RequestOptions.configured` before that attempt is sent.
        let retryable = Self.retryableMethods.contains(method.uppercased()) || idempotent
        let maxAttempts = max((config.enableRetry && (retryable || keyedCreate)) ? effectiveConfig.maxAttempts : 1, 1)
        let supportsKeys = idempotencySupport
        func eligible() -> Bool { retryable || (keyedCreate && supportsKeys.isHonoured) }
        var probed = false
        // SPEC §13 "Probe on ambiguity": only after a lost response, and only
        // while the call could still resend. The client retries at all and an
        // attempt is left (checked where the probe is chosen); the body can be sent again
        // (every RequestBody can: bytes and files are re-read, and a stream's
        // `open` is called per send); and the call's own time is not spent.
        // `timeoutInterval` bounds each attempt, not the call, so a timed-out
        // attempt leaves time; the caller's cancellation does not.
        func probes() -> Bool {
            keyedCreate && !probed && appExecutor == nil && config.enableRetry && !Task.isCancelled
                && supportsKeys.isUnknown
        }

        /// Outcome of a single attempt. Computed inside the do/catch below —
        /// which covers only the transport call and response classification —
        /// and acted on at the loop tail, so retry side effects (onRetry,
        /// backoff sleep, reauth) never run inside a catch clause.
        indirect enum AttemptDirective {
            case done(Data, HTTPURLResponse)
            case retry(error: any Error, delaySeconds: TimeInterval)
            case fail(any Error)
            /// A keyed create's lost response while its origin's support
            /// is unknown: probe, then `retry` if the probe left the origin
            /// honoured (the failed attempt counts), else `otherwise`.
            case probe(retry: AttemptDirective, otherwise: AttemptDirective)
        }

        for attempt in 1...maxAttempts {
            let info = RequestInfo(method: method, url: url, attempt: attempt)

            // SPEC §13 order: the SDK's request (re-authenticated on a retry),
            // then the caller's headers, then configure — rebuilt from the
            // SDK's copy on every attempt, so configure always sees the SDK's
            // last word and never its own previous edit. Applied before the
            // start hook and outside the do/catch below: a configure that moved
            // the origin, changed the method or touched the Idempotency-Key is
            // a usage error, not a transport failure to retry, and no attempt
            // was started: on a retry the call ends there, nothing more sent.
            let outgoing = try requestOptions.configured(request)
            // An only-if-cached request (configure's included) is answered by
            // a cache beneath, never the origin: it captures no token and
            // says nothing of key support.
            let cacheOnlyAttempt = SentRequest.cacheOnly(outgoing)

            // Notify hooks
            safeInvokeHooks { $0.onRequestStart(info) }

            let startTime = CFAbsoluteTimeGetCurrent()
            let directive: AttemptDirective

            do {
                let (data, response) = if let requestBody {
                    try await transport.data(for: outgoing, body: requestBody, requestOptions: requestOptions)
                } else {
                    try await transport.data(for: outgoing, requestOptions: requestOptions)
                }

                guard let httpResponse = response as? HTTPURLResponse else {
                    throw InvalidResponseTypeError()
                }
                // Before the store turns a 304 into a 200: what this attempt
                // said is what the next retry decision reads, and a token it
                // earned is kept though a retry's answer carries none.
                if !cacheOnlyAttempt {
                    observeSupport(httpResponse, requestURL: requestURL)
                    captureAttempt(httpResponse, requestURL: requestURL, requestOptions: requestOptions)
                }

                let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)

                // Handle 304 Not Modified — return cached data with a synthetic 200 response
                // so callers don't need to special-case 304 in their status checks.
                // Only a 304 from the origin the validator went to answers it:
                // a cross-origin hop dropped the validator, so a 304 from
                // there is that host's 3xx, not a revalidation. The 304's
                // headers win; a body header it omits (a page's Link or
                // X-Total-Count) comes from the entry, and the merge is stored
                // back, so a later 304 restores the latest continuation.
                if httpResponse.statusCode == 304, let validated, let cache, let storeKey,
                   isSameOrigin((httpResponse.url ?? requestURL).absoluteString, url) {
                    // A 304 marked stale answers from the entry it
                    // validated and stores nothing back (SPEC §17 step 2).
                    let merged = Self.isStale(httpResponse) ? validated : Self.revalidated(
                        validated, in: cache, key: storeKey, by: httpResponse, walk: requestOptions[PageWalk.Key.self])
                    let stored = Self.storedResponse(merged, url: requestURL, over: httpResponse)
                    safeInvokeHooks {
                        $0.onRequestEnd(info, result: RequestResult(
                            statusCode: 200, durationMs: durationMs, fromCache: true))
                    }
                    Revalidation.record(notModified: true)
                    directive = .done(stored.0, stored.1)
                } else {
                    if let storeKey { store(httpResponse, data, key: storeKey, walk: requestOptions[PageWalk.Key.self]) }

                    safeInvokeHooks {
                        $0.onRequestEnd(info, result: RequestResult(
                            statusCode: httpResponse.statusCode, durationMs: durationMs))
                    }

                    // Check if we should retry
                    let statusCode = httpResponse.statusCode
                    // SPEC §6 step 10: a 504 answering only-if-cached is a
                    // cache miss, never retried, whatever the retry set says.
                    let cacheMiss = statusCode == 504 && BasecampError.directivesIncludeOnlyIfCached(
                        outgoing.value(forHTTPHeaderField: "Cache-Control"))
                    if cacheMiss {
                        // Mapped here, from the request as sent (after
                        // configure), so the status mapping never re-reads
                        // it from the request before configure.
                        directive = .fail(BasecampError.cacheMiss(
                            message: BasecampError.cacheMissMessage(httpStatus: 504), httpStatus: 504))
                    } else {
                        // A 409 `idempotency_in_progress` to a keyed create is
                        // the server saying its first attempt is still
                        // running: retried like a 503, Retry-After honoured
                        // (SPEC §13 "Idempotency Keys"). Any other 409 is final.
                        // A keyed POST handed over retry-eligible (a wrapped
                        // DefaultExecutor gets an honoured create unkeyed, as
                        // idempotent) retries it too, as an unwrapped client does.
                        let retryWanted = effectiveConfig.retryOn.contains(statusCode)
                            || ((keyedCreate || retryable) && Self.isInProgress(httpResponse, data: data, to: outgoing))
                        var retry: AttemptDirective?
                        if retryWanted, attempt < maxAttempts {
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
                            retry = .retry(error: error, delaySeconds: delaySeconds)
                        }
                        if let retry, eligible() {
                            directive = retry
                        } else {
                            // Every GET in an observe pass counts, the store's or
                            // not: one fresh answer makes the pass not notModified.
                            if isGET { Revalidation.record(notModified: false) }
                            // A status is an answer, never a lost response:
                            // no probe (SPEC §13 "Probe on ambiguity").
                            directive = .done(data, httpResponse)
                        }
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
                } else if Self.isCacheLoadRefusal(error),
                    BasecampError.directivesIncludeOnlyIfCached(outgoing.value(forHTTPHeaderField: "Cache-Control"))
                {
                    // URLSession answers an only-if-cached request it has
                    // nothing stored for with this error instead of a 504: the
                    // same cache miss, never retried (SPEC §6 step 10).
                    directive = .fail(BasecampError.cacheMiss(
                        message: BasecampError.cacheMissMessage(httpStatus: nil), httpStatus: nil))
                } else {
                    let retry: AttemptDirective? = attempt < maxAttempts
                        ? .retry(error: error, delaySeconds: calculateDelay(
                            attempt: attempt,
                            baseDelayMs: effectiveConfig.baseDelayMs,
                            backoff: effectiveConfig.backoff,
                            retryAfter: nil))
                        : nil
                    // A transport that already speaks BasecampError keeps its
                    // own message; wrapping it in a second, vaguer .network
                    // would discard the only diagnostic the caller has.
                    let failure = AttemptDirective.fail(
                        error as? BasecampError
                            ?? BasecampError.network(message: "Network error", cause: error))
                    if let retry, eligible() {
                        directive = retry
                    } else if let retry, probes(), IdempotencyKey.isAmbiguous(transportError: error) {
                        // A lost response: the create may have committed. An
                        // honoured origin resends every lost response, so a
                        // probe leads to a resend whenever an attempt is left.
                        directive = .probe(retry: retry, otherwise: failure)
                    } else {
                        directive = failure
                    }
                }
            }

            // Loop tail — SPEC §7 steps 3.j (on_retry), 3.k (sleep), 3.l (refresh
            // auth), shared by the status and network retry paths. These run
            // outside any catch, so a CancellationError from the backoff sleep or
            // an error from re-authentication propagates raw — no phantom request
            // events for an attempt that already ended, no wrapping.
            var next = directive
            if case .probe(let retry, let otherwise) = directive {
                probed = true
                await probeIdempotencySupport(after: requestURL)
                next = supportsKeys.isHonoured ? retry : otherwise
            }
            switch next {
            case .done(let data, let response):
                return (data, response)
            case .fail(let error):
                throw error
            case .probe(_, let otherwise):
                // Unreachable: a probe resolves above, once per call.
                if case .done(let data, let response) = otherwise { return (data, response) }
                if case .fail(let error) = otherwise { throw error }
                throw BasecampError.network(message: "Request failed", cause: nil)
            case .retry(let error, let delaySeconds):
                safeInvokeHooks { $0.onRetry(info, attempt: attempt + 1, error: error, delaySeconds: delaySeconds) }

                try await Task.sleep(nanoseconds: Self.sleepNanoseconds(delaySeconds))

                refresh(liveTokens, on: &request)
                // Re-authenticate for retry (e.g. refresh expired token)
                _ = try await Self.authenticateRecording(authStrategy, &request)
                applyValidator(&request)
            }
        }

        // Should not reach here, but just in case
        throw BasecampError.network(message: "Request failed after \(maxAttempts) attempts", cause: nil)
    }

    /// Fetches a pagination follow-up page using the same auth context.
    package func fetchPage(
        url: String, requestOptions: RequestOptions = .init(), additionalHeaders: [String: String] = [:]
    ) async throws -> (Data, HTTPURLResponse) {
        guard let requestURL = URL(string: url) else {
            throw BasecampError.usage(message: "Invalid pagination URL: \(url)", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.timeoutInterval = config.timeoutInterval

        try assertSameOrigin(url)
        _ = try await Self.authenticateRecording(authStrategy, &request)

        // A follow-up page goes through the store as the first page does,
        // under the same rule (SPEC §13 "Cache Policy and Reactive Reads"): a
        // cacheOnly walk is answered page by page from it, or misses, sending
        // nothing.
        let usesStore = cache != nil && Self.storeApplies(requestOptions, additionalHeaders)
        if cache != nil, requestOptions[CachePolicy.Key.self] == .cacheOnly {
            return try cacheOnlyAnswer(usesStore: usesStore, url: url, request: request, requestOptions: requestOptions)
        }
        let storeKey = usesStore ? Self.storeKey(url, request) : nil

        request.setValue(config.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        Self.applyCachePolicy(method: "GET", requestOptions: requestOptions, to: &request)
        Self.setHeaders(additionalHeaders, on: &request)
        let validated = storeKey.flatMap { cache?.entry(for: $0) }
        if storeKey != nil { Self.bypassURLCache(&request) }
        if let validated { request.setValue(validated.etag, forHTTPHeaderField: "If-None-Match") }

        // Outside the do/catch: a configure that moved the origin is a usage
        // error (as is one that changed the method or touched the
        // Idempotency-Key), thrown before the page is sent, not a transport failure.
        let outgoing = try requestOptions.configured(request)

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
            // URLSession's answer to an only-if-cached page it has not stored
            // is a cache miss, as on the first page (SPEC §6 step 10).
            if Self.isCacheLoadRefusal(error),
               BasecampError.directivesIncludeOnlyIfCached(outgoing.value(forHTTPHeaderField: "Cache-Control")) {
                throw BasecampError.cacheMiss(message: BasecampError.cacheMissMessage(httpStatus: nil), httpStatus: nil)
            }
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
        if !SentRequest.cacheOnly(outgoing) {
            observeSupport(httpResponse, requestURL: requestURL)
        }

        if httpResponse.statusCode == 504,
           BasecampError.directivesIncludeOnlyIfCached(outgoing.value(forHTTPHeaderField: "Cache-Control")) {
            throw BasecampError.cacheMiss(message: BasecampError.cacheMissMessage(httpStatus: 504), httpStatus: 504)
        }
        guard let storeKey else {
            Revalidation.record(notModified: false)
            return (data, httpResponse)
        }
        if httpResponse.statusCode == 304, let validated, let cache,
           isSameOrigin((httpResponse.url ?? requestURL).absoluteString, url) {
            Revalidation.record(notModified: true)
            let merged = Self.isStale(httpResponse) ? validated : Self.revalidated(
                        validated, in: cache, key: storeKey, by: httpResponse, walk: requestOptions[PageWalk.Key.self])
            return Self.storedResponse(merged, url: requestURL, over: httpResponse)
        }
        store(httpResponse, data, key: storeKey, walk: requestOptions[PageWalk.Key.self])
        Revalidation.record(notModified: false)
        return (data, httpResponse)
    }

    // MARK: - The ETag store (SPEC §13, §17)

    /// The response headers an entry keeps and answers with: what a walk
    /// reads from a page besides its body.
    static let storedHeaderNames = ["Link", "X-Total-Count"]

    /// The entry a 304 answered, revalidated: the 304's own `ETag` and
    /// stored headers win where it sent them, and the merge is stored back
    /// over that entry (never over a newer one), so a later 304 restores
    /// the latest continuation rather than the first 200's.
    private static func revalidated(
        _ entry: ETagCache.Entry, in cache: ETagCache, key: String, by response: HTTPURLResponse, walk: PageWalk?
    ) -> ETagCache.Entry {
        cache.revalidate(
            url: key, snapshot: entry, etag: response.value(forHTTPHeaderField: "ETag"),
            headerNames: storedHeaderNames, responseURL: response.url, walk: walk,
            notModifiedValue: { response.value(forHTTPHeaderField: $0) })
    }

    /// Statuses that remove an entry (SPEC §13 "Stale on error"): the server
    /// refused the resource, so a later cacheOnly read must miss rather than
    /// resurrect it. A retryable failure (a 503) keeps it.
    static let evictingStatuses: Set<Int> = [401, 403, 404, 410]

    /// An entry's key: the URL and every credential header the auth strategy
    /// set on this request (the names `authenticateRecording` recorded), so a
    /// client reused under another identity never reads the last one's
    /// entries. Process-local: it is never logged, rendered or sent.
    static func storeKey(_ url: String, _ request: URLRequest) -> String {
        recordedAuthHeaderNames(in: request).reduce(url) { key, name in
            key + "\n" + name + ":" + (request.value(forHTTPHeaderField: name) ?? "")
        }
    }

    /// Whether the store takes part in a call: not when it carries
    /// `configure` (the request as sent is not the SDK's), any caller header
    /// (the response may depend on it), or a conditional header (the caller's
    /// own conditional GET). One rule for the first page and every other.
    /// A merge read's `Cache-Control: no-cache` is the SDK's, not the
    /// caller's (SPEC §18 rule 7): it steps the store aside only when the
    /// caller's own headers did.
    static func storeApplies(_ requestOptions: RequestOptions, _ additionalHeaders: [String: String]) -> Bool {
        requestOptions[IdempotencyProbeMark.self] != true
            && requestOptions.configure == nil
            && (requestOptions.headers.isEmpty || requestOptions[MergeReadHeaders.self] == .sdkOnly)
            && !additionalHeaders.keys.contains { RequestOptions.isConditionalHeaderName($0) }
    }

    /// A request the store takes part in skips any URLCache under the
    /// transport (SPEC §13 "Revalidated responses"). A URLCache holding the
    /// same response answers the origin's 304 to the store's `If-None-Match`
    /// with its own stored 200, so the store would never see the 304 and
    /// `observe` could never say `notModified`. The store is the cache here.
    static func bypassURLCache(_ request: inout URLRequest) {
        request.cachePolicy = .reloadIgnoringLocalCacheData
    }

    /// A cacheOnly GET under a client with a store: the entry as a 200, or a
    /// cache miss, nothing sent. When the store steps aside it is a miss, after
    /// `configure` has run and been checked as it would be before a send.
    private func cacheOnlyAnswer(
        usesStore: Bool, url: String, request: URLRequest, requestOptions: RequestOptions
    ) throws -> (Data, HTTPURLResponse) {
        guard usesStore else {
            _ = try requestOptions.configured(request)
            throw BasecampError.cacheMiss(message: BasecampError.cacheMissMessage(httpStatus: nil), httpStatus: nil)
        }
        guard let entry = cache?.entry(for: Self.storeKey(url, request)) else {
            throw BasecampError.cacheMiss(message: BasecampError.cacheMissMessage(httpStatus: nil), httpStatus: nil)
        }
        WalkTags.record(entry.walkTag)
        return Self.storedResponse(entry, url: request.url!)
    }

    /// An entry as a 200: the headers of `response` (a 304) when given, with
    /// the entry's stored headers wherever it lacks them, at the URL the
    /// response came from (a 304's own, else the entry's).
    private static func storedResponse(
        _ entry: ETagCache.Entry, url: URL, over response: HTTPURLResponse? = nil
    ) -> (Data, HTTPURLResponse) {
        var headers = response?.allHeaderFields as? [String: String] ?? ["Content-Type": "application/json"]
        for (name, value) in entry.headers
        where !headers.keys.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            headers[name] = value
        }
        let synthetic = HTTPURLResponse(
            url: response?.url ?? entry.url ?? url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!
        return (entry.data, synthetic)
    }

    /// Stores a 200 that carries an ETag, tagged with its page walk if any
    /// (held, for a walk the store holds); removes the entry on a refusal.
    /// A 200 marked `Freshness: stale` is never stored, and the entry held
    /// stays (SPEC §13 "Read-Your-Writes Tokens", §17 step 3).
    private func store(_ response: HTTPURLResponse, _ data: Data, key: String, walk: PageWalk?) {
        guard let cache else { return }
        if response.statusCode == 200, let etag = response.value(forHTTPHeaderField: "ETag"), !etag.isEmpty {
            guard !Self.isStale(response) else { return }
            var headers: [String: String] = [:]
            for name in Self.storedHeaderNames {
                if let value = response.value(forHTTPHeaderField: name) { headers[name] = value }
            }
            cache.store(url: key, data: data, etag: etag, headers: headers, responseURL: response.url, walk: walk)
        } else if Self.evictingStatuses.contains(response.statusCode) {
            cache.remove(key)
        }
    }

    /// Authenticated GET without redirect following, under the SPEC §14 hop-1
    /// retry policy. Fires request hooks. Used by downloadURL for the first hop.
    ///
    /// The policy is fixed and passed here directly rather than looked up by
    /// operation: `DownloadURL` is deliberately absent from
    /// `behavior-model.json`, so there is no per-operation `RetryConfig` to
    /// resolve and no public numeric knob for the attempt count. Disabling
    /// retry collapses the hop to exactly one attempt.
    package func performDownloadRequest(
        url: String, additionalHeaders: [String: String] = [:],
        retryPolicy: RetryConfig = HTTPClient.downloadRetryPolicy,
        liveTokens: ExecutorRequest.LiveTokens? = nil
    ) async throws -> (Data, HTTPURLResponse) {
        guard let requestURL = URL(string: url) else {
            // SPEC §9: this URL can carry a signed credential — render its
            // origin alone, projected from a parse, or the fixed token.
            throw BasecampError.usage(message: "Invalid URL: \(Self.urlOriginForDisplay(url))", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.timeoutInterval = config.timeoutInterval

        // Attempt 1's auth runs here, outside the loop, matching performRequest:
        // a failing strategy surfaces raw, before any request hook fires. The
        // origin is checked first, as performRequest checks it: a wrapped
        // DefaultExecutor can be handed a URL on another client's origin.
        try assertSameOrigin(url, display: Self.urlOriginForDisplay(url))
        _ = try await Self.authenticateRecording(authStrategy, &request)
        request.setValue(config.userAgent, forHTTPHeaderField: "User-Agent")
        Self.setHeaders(additionalHeaders, on: &request)
        let onlyIfCached = BasecampError.carriesOnlyIfCached(additionalHeaders)

        let maxAttempts = max(config.enableRetry ? retryPolicy.maxAttempts : 1, 1)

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
                if !onlyIfCached {
                    observeSupport(httpResponse, requestURL: requestURL)
                    captureAttempt(httpResponse, requestURL: requestURL, requestOptions: RequestOptions())
                }

                let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
                safeInvokeHooks {
                    $0.onRequestEnd(info, result: RequestResult(
                        statusCode: httpResponse.statusCode, durationMs: durationMs))
                }

                let statusCode = httpResponse.statusCode
                if statusCode == 504, onlyIfCached {
                    // The origin's answer to only-if-cached (SPEC §6 step 10),
                    // as on any other request: a cache miss, never retried.
                    directive = .fail(BasecampError.cacheMiss(
                        message: BasecampError.cacheMissMessage(httpStatus: 504), httpStatus: 504))
                } else if retryPolicy.retryOn.contains(statusCode), attempt < maxAttempts {
                    let retryAfter = BasecampError.parseRetryAfter(
                        httpResponse.value(forHTTPHeaderField: "Retry-After"))
                    let delaySeconds = calculateDelay(
                        attempt: attempt,
                        baseDelayMs: retryPolicy.baseDelayMs,
                        backoff: retryPolicy.backoff,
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
                        baseDelayMs: retryPolicy.baseDelayMs,
                        backoff: retryPolicy.backoff,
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

                refresh(liveTokens, on: &request)
                // Re-authenticate every attempt so a rotated token is picked up.
                try await authStrategy.authenticate(&request)
            }
        }

        throw BasecampError.network(message: "Download failed after \(maxAttempts) attempts", cause: nil)
    }

    /// Unauthenticated GET on the transport's `signedDownloadTransport`, never
    /// the transport itself (SPEC §14 "Hop Transports"): that carries the
    /// caller's request-level layers, which can add a credential. No hooks,
    /// no retry, and no redirect following: the signed URL is the one
    /// destination the API host named, and a redirect from it is handed back
    /// for `downloadURL` to refuse (SPEC §14 "Hop-2 Redirect Policy"). Used by
    /// downloadURL for the signed-URL hop, with or without an app executor.
    package func fetchSignedDownload(url: String) async throws -> (Data, HTTPURLResponse) {
        guard let requestURL = URL(string: url) else {
            // SPEC §9: the signed URL is a credential — render its origin
            // alone, projected from a parse, or the fixed token.
            throw BasecampError.usage(message: "Invalid URL: \(Self.urlOriginForDisplay(url))", hint: nil)
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = "GET"
        request.timeoutInterval = config.timeoutInterval
        // Belt and braces for a hop-2 transport the caller named: a session
        // with cookie storage still neither sends nor stores one here.
        request.httpShouldHandleCookies = false

        do {
            // The no-redirect entry point, as on hop 1. `data(for:)` would follow
            // wherever the storage host pointed — stripping credentials on a
            // cross-origin hop, but still delivering the final body as if it
            // were the requested file (#805).
            let (data, response) = try await transport.signedDownloadTransport.dataNoRedirect(for: request)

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

    /// Attach-point backstop: refuse to attach credentials to a foreign
    /// origin, or to send them over plain HTTP (SPEC §9). Localhost is carved
    /// out for dev/test; a `developmentHTTPHosts` host is exempt from the
    /// HTTPS check alone, after the same-origin check has passed. `BasecampClient` refuses an HTTP base URL when it is
    /// built; a `DefaultExecutor` is refused here, before its strategy runs.
    /// `display` replaces the URL in the message where it may carry a
    /// signed credential (a download's hop 1).
    private func assertSameOrigin(_ url: String, display: String? = nil) throws {
        if isLocalhost(url) { return }
        guard isSameOrigin(url, config.baseURL) else {
            throw BasecampError.usage(
                message: "Refusing to send credentials to a different origin than the configured base URL: \(display ?? BasecampError.truncate(url))",
                hint: nil
            )
        }
        guard URL(string: url)?.scheme?.lowercased() == "https"
            || permitsCleartext(url, developmentHosts: config.developmentHTTPHosts) else {
            throw BasecampError.usage(
                message: "Refusing to send credentials over plain HTTP: \(display ?? BasecampError.truncate(url))",
                hint: "Use an https base URL; only localhost and developmentHTTPHosts may use http.")
        }
    }

    private func calculateDelay(
        attempt: Int,
        baseDelayMs: UInt64,
        backoff: RetryBackoff,
        retryAfter: Int?
    ) -> TimeInterval {
        Self.retryDelay(attempt: attempt, baseDelayMs: baseDelayMs, backoff: backoff, retryAfter: retryAfter)
    }

    /// The sleep before the attempt after `attempt` (1-based), in seconds:
    /// SPEC §7 step 3h. Shared with `RequestExecutor/retrying(maxDelay:isRetryable:)`.
    static func retryDelay(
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

extension HTTPClient {
    /// The `URLProtocol` property a request carries the names of the headers
    /// its auth strategy set, so the transport's redirect policy can drop
    /// exactly those across an origin, descriptive names included (SPEC §13
    /// "Redirect Handling").
    static let authHeaderNamesProperty = "com.basecamp.sdk.auth-header-names"

    /// Runs the strategy and records, on the request, every header it added
    /// or changed (lower-cased), together with any recorded before. Returns
    /// what this run set.
    static func authenticateRecording(
        _ strategy: any AuthStrategy, _ request: inout URLRequest
    ) async throws -> Set<String> {
        let before = lowercasedHeaders(request)
        try await strategy.authenticate(&request)
        let after = lowercasedHeaders(request)
        let names = Set(after.filter { before[$0.key] != $0.value }.keys)
        let recorded = Set(recordedAuthHeaderNames(in: request)).union(names)
        if !recorded.isEmpty {
            let mutable = (request as NSURLRequest).mutableCopy() as! NSMutableURLRequest
            URLProtocol.setProperty(recorded.sorted(), forKey: authHeaderNamesProperty, in: mutable)
            request = mutable as URLRequest
        }
        return names
    }

    /// Sets the tokens live now on a retry (SPEC §13 "Attach"): one an
    /// earlier attempt earned goes out, and an expired one doesn't. Nil for a
    /// request that carries none, or that came through an app's executor,
    /// whose headers are sent as given.
    func refresh(_ live: ExecutorRequest.LiveTokens?, on request: inout URLRequest) {
        guard let live else { return }
        let tokens = freshAfter.requestHeader()
        if live.ownsFreshAfter { request.setValue(tokens, forHTTPHeaderField: Self.freshAfterHeader) }
        if live.ownsCacheControl {
            request.setValue(tokens == nil ? nil : "no-cache", forHTTPHeaderField: "Cache-Control")
        }
    }

    /// Sets an executor request's headers, as given, except a header the auth
    /// strategy set on this request: the strategy's credential wins on every
    /// attempt, as the re-authentication before a retry would make it win
    /// there anyway (SPEC §13: the default executor owns auth).
    static func setHeaders(_ headers: [String: String], on request: inout URLRequest) {
        let strategyOwned = Set(recordedAuthHeaderNames(in: request))
        for (name, value) in headers where !strategyOwned.contains(name.lowercased()) {
            request.setValue(value, forHTTPHeaderField: name)
        }
    }

    /// The header names recorded by `authenticateRecording`, sorted.
    static func recordedAuthHeaderNames(in request: URLRequest) -> [String] {
        (URLProtocol.property(forKey: authHeaderNamesProperty, in: request) as? [String]) ?? []
    }

    private static func lowercasedHeaders(_ request: URLRequest) -> [String: String] {
        Dictionary((request.allHTTPHeaderFields ?? [:]).map { ($0.key.lowercased(), $0.value) }) { _, last in last }
    }
}

// MARK: - Request Executor (SPEC §13)

extension HTTPClient {
    /// The SDK's cache policy in HTTP's terms (SPEC §13 "Cache Policy and
    /// Reactive Reads", no SDK store): on a GET, `cacheOnly` is
    /// `Cache-Control: only-if-cached` and `networkOnly` is `no-cache`, set
    /// before the caller's headers so a caller `Cache-Control` replaces it.
    static func applyCachePolicy(method: String, requestOptions: RequestOptions, to request: inout URLRequest) {
        guard method.uppercased() == "GET",
              let directive = requestOptions[CachePolicy.Key.self]?.directive else { return }
        request.setValue(directive, forHTTPHeaderField: "Cache-Control")
    }

    /// Builds the request every call site hands to an executor: the
    /// descriptive headers, the policy `Cache-Control`, then the caller's
    /// validated headers (SPEC §13 "Order on each request"). Never
    /// `Authorization`. Refused caller headers are a `usage` error here,
    /// before anything is sent.
    package func makeRequest(
        _ operation: OperationInfo,
        method: String,
        url: String,
        body: RequestBody? = nil,
        idempotent: Bool,
        requestOptions: RequestOptions,
        kind: ExecutorRequest.Kind,
        keyless: Bool = false
    ) throws -> ExecutorRequest {
        try requestOptions.validate()
        guard let requestURL = URL(string: url) else {
            // A download URL can carry a signed credential: its origin alone (SPEC §9).
            switch kind {
            case .download: throw BasecampError.usage(message: "Invalid URL: \(Self.urlOriginForDisplay(url))", hint: nil)
            case .page: throw BasecampError.usage(message: "Invalid pagination URL: \(url)", hint: nil)
            case .operation: throw BasecampError.usage(message: "Invalid URL: \(url)", hint: nil)
            }
        }
        var headers: [String: String] = ["User-Agent": config.userAgent]
        let upperMethod = method.uppercased()
        let isDownload: Bool = if case .download = kind { true } else { false }
        if !isDownload {
            headers["Accept"] = "application/json"
            if let body { headers["Content-Type"] = body.contentType }
            if upperMethod == "GET", let directive = requestOptions[CachePolicy.Key.self]?.directive {
                headers["Cache-Control"] = directive
            }
        }
        // Hop 1 of a download is a binary GET: User-Agent only (SPEC §13),
        // and the read-your-writes tokens, as on any read.
        // SPEC §13 "Read-Your-Writes Tokens": a read on the API origin carries
        // the live tokens, and no-cache so no cache beneath answers it from a
        // copy stored before the writes, after the SDK's own headers and
        // before the caller's, which replace them. Never on a cache-only read
        // (the cacheOnly policy, or the caller's own `Cache-Control:
        // only-if-cached`, which a download's hop 1 never sends) or under
        // `omit`.
        let callerCacheOnly = !isDownload && BasecampError.carriesOnlyIfCached(requestOptions.headers)
        var liveTokens: ExecutorRequest.LiveTokens?
        if upperMethod == "GET" || upperMethod == "HEAD",
           !(upperMethod == "GET" && requestOptions[CachePolicy.Key.self] == .cacheOnly),
           !callerCacheOnly,
           requestOptions[FreshnessMode.Key.self] != .omit,
           isSameOrigin(url, config.baseURL)
        {
            // What a retry may set again: only the headers that are the
            // SDK's to set, not one a caller header replaces.
            let callerNames = isDownload ? [] : Set(requestOptions.headers.map { $0.key.lowercased() })
            liveTokens = ExecutorRequest.LiveTokens(
                ownsFreshAfter: !callerNames.contains(Self.freshAfterHeader.lowercased()),
                ownsCacheControl: headers["Cache-Control"] == nil && !callerNames.contains("cache-control"))
            if let tokens = freshAfter.requestHeader() {
                headers[Self.freshAfterHeader] = tokens
                if headers["Cache-Control"] == nil { headers["Cache-Control"] = "no-cache" }
            }
        }
        // SPEC §13 "Idempotency Keys": a create Gate 2 does not already make
        // retryable carries a key, minted once per call, here, outside the
        // retry loop, so every attempt sends the same one. A caller's own key
        // (validated above) is sent as given instead. `keyless` is the one
        // resend of a create whose minted key the server refused: no key.
        var keyedCreate = false
        var mintedKey: String?
        if upperMethod == "POST", !idempotent, case .operation = kind, !keyless {
            keyedCreate = true
            if IdempotencyKey.callerKey(requestOptions.headers) == nil {
                let key = IdempotencyKey.mint()
                headers[IdempotencyKey.headerName] = key
                mintedKey = key
            }
        }
        if !isDownload {
            for (name, value) in requestOptions.headers {
                // Replace a same-named descriptive header whatever its case
                // (Cache-Control, Fresh-After and Idempotency-Key can collide:
                // the owned ones are refused).
                if let existing = headers.keys.first(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
                    headers[existing] = nil
                }
                headers[name] = value
            }
        }
        let methodIdempotent = Self.retryableMethods.contains(upperMethod)
        // SPEC §7 Gate 2: a POST is retry-eligible when its operation is
        // idempotent, or when it carries a key and its origin honours keys.
        // What the request reports (to an app executor) is that, as of now;
        // the client's own stack reads it again at each retry decision.
        let honoured = keyedCreate && idempotencySupport.isHonoured
        // The cache policy is a GET's (SPEC §13 "Cache Policy and Reactive
        // Reads"): on any other method it reaches the executor as default, so
        // a composite's write called with cacheOnly is sent, not refused as
        // a miss.
        var options = requestOptions
        if method.uppercased() != "GET", let policy = options[CachePolicy.Key.self], policy != .default {
            options = options.with(CachePolicy.Key.self, .default)
        }
        // A page walk is a GET's (SPEC §13 "Page walks"): nothing else stores a page.
        if method.uppercased() != "GET", options[PageWalk.Key.self] != nil {
            options[PageWalk.Key.self] = nil
        }
        var request = ExecutorRequest(
            operation: operation, method: method, url: requestURL, headers: headers, body: body,
            idempotent: methodIdempotent || idempotent || honoured, requestOptions: options, kind: kind)
        request.keyedCreate = keyedCreate
        request.mintedKey = mintedKey
        request.liveTokens = liveTokens
        // The client's retry cap (SPEC §13 "No retry"): with retries off, the
        // policy handed to an executor allows one attempt.
        if !config.enableRetry {
            let policy = request.retryPolicy
            request.retryPolicy = RetryConfig(
                maxAttempts: 1, baseDelayMs: policy.baseDelayMs, backoff: policy.backoff, retryOn: policy.retryOn)
        }
        return request
    }

    /// Authorizes a prepared request (SPEC §13 "Prepared Requests") with the
    /// client's auth strategy, as the default stack authorizes a request it
    /// sends. A client built on an app executor leaves it unauthorized: the
    /// app's runtime owns auth, and this client has no strategy to run.
    package func authorizePrepared(_ request: inout URLRequest) async throws {
        guard appExecutor == nil else { return }
        _ = try await Self.authenticateRecording(authStrategy, &request)
    }

    /// Whether the client has a store of its own (the ETag cache) that can
    /// answer a cacheOnly read.
    var hasStore: Bool { cache != nil }

    /// Whether a body's `onProgress` is called as bytes go out: the app
    /// executor's declaration, or, on the default stack, whether its transport
    /// is `URLSessionTransport` (whose session delegate reports sent bytes).
    var supportsUploadProgress: Bool {
        if let appExecutor { return appExecutor.supportsUploadProgress }
        return transport is URLSessionTransport
    }

    /// Sends a request through the client's executor: the app's, when the
    /// client was built on one, and otherwise the default stack, exactly as
    /// before the seam existed.
    package func send(_ request: ExecutorRequest) async throws -> (Data, HTTPURLResponse) {
        // Each call settles on a record of its own: one inherited from an
        // enclosing call (a Task started from its hook carries its
        // task-locals) speaks of that call's request, not this one's.
        let sent = SentRequest()
        let (data, response) = if let appExecutor {
            // An app executor's retries are its own: it never sees a keyed
            // create as anything but the request it is, so a wrapped
            // DefaultExecutor neither probes nor re-reads support. Nothing
            // beneath it writes to a record: a wrapped DefaultExecutor's
            // client captures into its own jar, which is no capture of this
            // call, so settlement here is this call's one capture.
            try await SentRequest.$current.withValue(nil) {
                try await executeOnApp(appExecutor, Self.unkeyed(request))
            }
        } else {
            try await SentRequest.$current.withValue(sent) { try await perform(request) }
        }
        // Above the executor, before anything decodes or maps the response
        // (SPEC §13 "Read-Your-Writes Tokens", "Idempotency Keys"), judged
        // by the request the last attempt sent, after configure.
        try settleConsistency(request, response, sentCacheOnly: sent.wasCacheOnly, captured: sent.wasCaptured)
        return (data, response)
    }

    /// The default stack for one `ExecutorRequest`: the entry point its kind
    /// names, with its headers and body as given. This is what
    /// `DefaultExecutor/execute(_:)` runs, and what a client with no executor
    /// runs.
    package func perform(_ request: ExecutorRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url.absoluteString
        switch request.kind {
        case .page:
            return try await fetchPage(
                url: url, requestOptions: request.requestOptions, additionalHeaders: request.headers)
        case .download:
            return try await performDownloadRequest(
                url: url, additionalHeaders: request.headers, retryPolicy: request.retryPolicy,
                liveTokens: request.liveTokens)
        case .operation:
            // Bytes with no progress to report go as `httpBody`, as they
            // always have; a file, a stream, or bytes whose progress the
            // caller wants go through the transport's body entry point.
            var bodyData: Data?
            var streamBody: RequestBody?
            if let body = request.body {
                if case .data(let data) = body.source, body.onProgress == nil {
                    bodyData = data
                } else {
                    streamBody = body
                }
            }
            // A keyed create on this client's own stack runs under its
            // operation's whole declared block, gated at each decision by its
            // origin's support (SPEC §7 Gate 2), not by the one-attempt policy
            // it reported when built while support was not yet known.
            // Its `idempotent` is the declared one (false: a keyed create is
            // a POST of an operation that is not idempotent), never the
            // support it was built under, which the loop reads live.
            let keyed = request.keyedCreate && appExecutor == nil
            var retryConfig = request.retryPolicy
            if keyed, case .operation(let declared) = request.kind { retryConfig = declared ?? .default }
            return try await performRequest(
                method: request.method, url: url, body: bodyData, contentType: request.body?.contentType,
                retryConfig: retryConfig, idempotent: keyed ? false : request.idempotent,
                requestOptions: request.requestOptions, additionalHeaders: request.headers,
                requestBody: streamBody, keyedCreate: keyed, liveTokens: request.liveTokens)
        }
    }

    /// One `execute` on the app's executor (SPEC §13 "Request Executor"): no
    /// auth, no retry, no cache, no redirect policy. Request hooks fire once
    /// around it, with attempt 1; `onRetry` never does.
    private func executeOnApp(
        _ executor: any RequestExecutor, _ request: ExecutorRequest
    ) async throws -> (Data, HTTPURLResponse) {
        if request.requestOptions.configure != nil {
            throw BasecampError.usage(
                message: "RequestOptions.configure is not supported with a RequestExecutor",
                hint: "configure mutates the default executor's URLRequest, which an app executor never builds; set headers or values instead")
        }
        // Download URLs can carry a signed credential: hooks and errors see
        // origin and path only (SPEC §9, §14).
        let isDownload: Bool = if case .download = request.kind { true } else { false }
        let hookURL = isDownload
            ? Self.stripQueryAndFragment(request.url.absoluteString) : request.url.absoluteString
        let info = RequestInfo(method: request.method, url: hookURL, attempt: 1)
        safeInvokeHooks { $0.onRequestStart(info) }
        let startTime = CFAbsoluteTimeGetCurrent()

        let response: ExecutorResponse
        do {
            // The log is not handed down into execute: what observe counts is
            // the response the executor returns, flag and all (below), never
            // what a wrapped DefaultExecutor's store saw beneath it.
            response = try await Revalidation.$current.withValue(nil) {
                try await WalkTags.$current.withValue(nil) { try await executor.execute(request) }
            }
        } catch {
            let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
            safeInvokeHooks { $0.onRequestEnd(info, result: RequestResult(statusCode: 0, durationMs: durationMs)) }
            // A failed GET counts too, so a read that catches it and returns
            // something else is not reported as the cached value.
            if request.method.uppercased() == "GET" { Revalidation.record(notModified: false) }
            throw Self.mapExecutorError(
                error, isDownload: isDownload,
                onlyIfCached: BasecampError.carriesOnlyIfCached(request.headers)
                    || (request.method.uppercased() == "GET" && request.requestOptions[CachePolicy.Key.self] == .cacheOnly))
        }
        let durationMs = Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
        // SPEC §13 "Revalidated responses": the flag counts only on a GET
        // answered 2xx. A returned 304 is still api_error whatever it says.
        let isGET = request.method.uppercased() == "GET"
        let revalidated = isGET && (200...299).contains(response.status) && response.notModified
        safeInvokeHooks {
            $0.onRequestEnd(info, result: RequestResult(
                statusCode: response.status, durationMs: durationMs, fromCache: revalidated))
        }
        // Every GET counts toward an observe pass: one fresh answer, or an
        // executor that leaves the flag false, makes it not notModified.
        if isGET { Revalidation.record(notModified: revalidated) }
        // SPEC §13 "Page walks": the tag a cache-only answer was stored with,
        // read as the flag is, on a GET answered 2xx.
        if isGET && (200...299).contains(response.status) { WalkTags.record(response.walkTag) }
        // SPEC §13 "A final status, 200 to 599": a 1xx is an interim
        // response the executor's stack should have consumed, and a number
        // outside 100 to 599 is no status at all. Either is a defect in the
        // executor, refused before §6 maps anything.
        guard (200...599).contains(response.status) else {
            throw BasecampError.usage(
                message: "The RequestExecutor returned status \(response.status); an executor returns the final response's status, 200 to 599",
                hint: "A 1xx is an interim response the executor's HTTP stack must consume before returning")
        }
        guard let httpResponse = HTTPURLResponse(
            url: response.url ?? request.url, statusCode: response.status,
            httpVersion: "HTTP/1.1", headerFields: response.headers)
        else {
            throw Self.invalidResponseType
        }
        // A 200 the executor's store made of a 304 replays old headers, so it
        // withdraws no support (SPEC §13 "Support, per origin").
        // A cache-only answer came from the executor's store, never the
        // origin: it says nothing of key support, either way.
        if !Self.isCacheOnly(request) {
            observeSupport(httpResponse, requestURL: request.url, revalidated: revalidated)
        }
        return (response.body, httpResponse)
    }

    /// URLSession's "nothing stored for this only-if-cached request"
    /// (`URLError.cannotLoadFromNetwork`), raw or as a `.network` cause.
    static func isCacheLoadRefusal(_ error: any Error) -> Bool {
        if (error as? URLError)?.code == .cannotLoadFromNetwork { return true }
        if case .network(_, let cause)? = error as? BasecampError,
            (cause as? URLError)?.code == .cannotLoadFromNetwork
        {
            return true
        }
        return false
    }

    /// SPEC §13's table of executor outcomes. Only the outcomes the SDK acts
    /// on are translated: cancellation propagates as Swift's own
    /// `CancellationError`, `ExecutorError.cacheMiss` (and URLSession's
    /// `cannotLoadFromNetwork` on a cache-only request) is `cacheMiss`, and
    /// `ExecutorError.timedOut` is a retryable `network`. A `BasecampError`
    /// (a wrapped `DefaultExecutor`'s verdict) surfaces as it is, and so does
    /// any other error: the executor's failures are the app's, so the caller
    /// gets the same instance, not wrapped, copied or projected ("The
    /// executor's own errors are the app's"). A download's hop 1 is the one
    /// exception: a transport error there renders the URL it failed on, which
    /// may be the signed credential, so anything but a typed outcome or a
    /// non-network `BasecampError` is the fixed, projected `network` (§9, §14).
    static func mapExecutorError(_ error: any Error, isDownload: Bool, onlyIfCached: Bool = false) -> any Error {
        if isCancellation(error) { return CancellationError() }
        // URLSession's "nothing stored" is a cache miss only for a request that
        // asked not to reach the origin; otherwise it is a failure to send.
        if onlyIfCached, isCacheLoadRefusal(error) {
            return BasecampError.cacheMiss(message: BasecampError.cacheMissMessage(httpStatus: nil), httpStatus: nil)
        }
        if let executorError = error as? ExecutorError {
            switch executorError {
            case .cacheMiss:
                return BasecampError.cacheMiss(message: BasecampError.cacheMissMessage(httpStatus: nil), httpStatus: nil)
            case .timedOut:
                return BasecampError.network(message: "Request timed out", cause: ExecutorError.timedOut)
            }
        }
        // A non-network BasecampError (a wrapped DefaultExecutor's verdict) is
        // final on any request, a download's hop 1 included.
        if let basecampError = error as? BasecampError, !isTransportNetworkFailure(basecampError) {
            return basecampError
        }
        if isDownload { return projectedDownloadError(error, message: "Network error") }
        // Everything else is the executor's own error, the instance it threw.
        // A wrapped DefaultExecutor already speaks .network for a transport
        // failure, projected (`DefaultExecutor.typedOutcome`).
        return error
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

extension HTTPClient {
    /// Who holds a walk's writes for this client: the app executor, when it
    /// stages walks; else the SDK's own store; else no one.
    var pageWalkStaging: (any PageWalkStaging)? {
        if let appExecutor { return appExecutor as? any PageWalkStaging }
        return cache
    }

    /// Runs one page walk (SPEC §13 "Page walks"): a fresh id, begun on the
    /// store that stages walks, finished exactly once, committed when `body`
    /// returns and dropped when it throws (cancellation included). With no
    /// store and no app executor nothing stores a page, so there is no walk
    /// and `body` gets nil. `walks` false is the same, for a read that is not
    /// a walk.
    func runPageWalk<R>(_ walks: Bool = true, _ body: (String?) async throws -> R) async throws -> R {
        guard walks, appExecutor != nil || cache != nil else { return try await body(nil) }
        let id = UUID().uuidString
        let staging = pageWalkStaging
        await staging?.beginWalk(id)
        let result: R
        do {
            result = try await body(id)
        } catch {
            await Self.finish(staging, id, commit: false)
            throw error
        }
        await Self.finish(staging, id, commit: true)
        return result
    }

    /// Finishes a walk in a task of its own, so a cancelled read still ends it:
    /// a store whose writes stop on cancellation would otherwise skip the call.
    private static func finish(_ staging: (any PageWalkStaging)?, _ id: String, commit: Bool) async {
        guard let staging else { return }
        await Task { await staging.finishWalk(id, commit: commit) }.value
    }
}
