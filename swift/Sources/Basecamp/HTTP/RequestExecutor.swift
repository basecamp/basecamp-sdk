import Foundation

/// The seam above the SDK's retry, auth and cache loop (SPEC §13 "Request
/// Executor").
///
/// Generated operations describe the request; the executor decides how to send
/// it. A client built with no executor sends through the SDK's own stack, which
/// is also public as `DefaultExecutor`. A client built with
/// `BasecampClient/init(executor:userAgent:config:hooks:)` hands every API
/// request to the app's executor and steps aside entirely: no auth, no retry,
/// no ETag cache, no redirect policy. Each call (each page of a walk) is
/// exactly one `execute(_:)`, whatever comes back.
///
/// Throw `ExecutorError/cacheMiss` for a cache-only read the executor cannot
/// answer, `ExecutorError/timedOut` when it gave up waiting, and let Swift's
/// own cancellation (`CancellationError`, `URLError(.cancelled)`) propagate.
/// Any other error reaches the caller as the executor threw it: the same
/// instance, not wrapped as `BasecampError/network(message:cause:)`, since an
/// app executor's failures are already in the app's vocabulary (SPEC §13
/// "The executor's own errors are the app's"). A `BasecampError` the executor
/// throws (a wrapped `DefaultExecutor` does) surfaces as it is. On a
/// download's first hop any other error is still the fixed `network` error,
/// since it may render the signed URL (SPEC §9, §14).
public protocol RequestExecutor: Sendable {
    /// Sends one request and returns the final response, whatever its status.
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse

    /// Whether this executor calls a body's `RequestBody/onProgress` as bytes
    /// go out (SPEC §13 "Bodies"). False unless the executor says otherwise.
    /// The SDK never depends on progress firing; a caller that shows upload
    /// progress reads `BasecampClient/supportsUploadProgress` and shows an
    /// indeterminate state when it is false.
    var supportsUploadProgress: Bool { get }
}

extension RequestExecutor {
    public var supportsUploadProgress: Bool { false }
}

/// One API request, as the SDK built it (SPEC §13 "Request Executor").
public struct ExecutorRequest: Sendable {
    /// What the call is (SPEC §12).
    public let operation: OperationInfo
    /// The method the SDK built. Never changed after this point.
    public let method: String
    /// Absolute, on the API origin (a walk's next page is same-origin by §8).
    public let url: URL
    /// `User-Agent`, `Accept`, `Content-Type`, the cache-policy
    /// `Cache-Control` (SPEC §13 "Cache Policy and Reactive Reads") and the
    /// caller's validated headers. Never `Authorization`: the executor
    /// authenticates.
    public let headers: [String: String]
    /// The body, if any. JSON bodies are `.data`; the raw upload operations
    /// can carry a file or a stream.
    public let body: RequestBody?
    /// Whether resending after a lost answer is safe: the method is GET, HEAD,
    /// PUT or DELETE, the operation is marked idempotent, or the request is a
    /// create carrying an `Idempotency-Key`, built while the client's API
    /// origin honours keys (SPEC §7 Gate 2, §13 "Idempotency Keys"); resend
    /// that one only with the same key.
    public let idempotent: Bool
    /// The call's options, values untouched. `CachePolicy/Key` is how a
    /// caller (or `observe`) asks for a cache-only read.
    public let requestOptions: RequestOptions
    /// The operation's own SPEC §7 retry policy, read-only: what the default
    /// executor would do with this request (`maxAttempts` is 1 when a resend
    /// is not safe, and for a walk's follow-up page, which the default stack
    /// sends once). The SDK never retries under an app executor; an executor
    /// that wants the SDK's retry behaviour honours this rather than guessing.
    /// `DefaultExecutor` honours the whole of it (`retryOn`, `maxAttempts`,
    /// delay and backoff), so a wrapper that narrows or caps it before
    /// delegating changes what the default stack does. A request built with
    /// no policy carries the one the default stack always applied.
    public var retryPolicy: RetryConfig

    /// Which of the default stack's entry points this request is, so a
    /// wrapped `DefaultExecutor` sends it exactly as an unwrapped client
    /// would. An app executor never needs it.
    package let kind: Kind

    /// Whether this is a keyed create (SPEC §13 "Idempotency Keys"): a POST
    /// of an operation that is not idempotent, carrying an `Idempotency-Key`.
    /// On the client's own stack it is retry-eligible while its origin
    /// honours keys, read at each retry decision, and may probe once. Cleared
    /// on the copy an app executor gets, whose retries are its own.
    package var keyedCreate = false

    /// The key the SDK minted for this call, nil when the caller passed
    /// their own: only a minted key is dropped on a 400
    /// `idempotency_unsupported`.
    package var mintedKey: String? = nil

    /// On a read that carries the live tokens, which of their headers are the
    /// SDK's to set, so the client's own stack reads the jar again for each
    /// retry (SPEC §13 "Attach").
    package var liveTokens: LiveTokens? = nil

    /// Which of the read-your-writes headers a caller header doesn't replace.
    package struct LiveTokens: Sendable {
        var ownsFreshAfter: Bool
        var ownsCacheControl: Bool
    }

    package enum Kind: Sendable {
        /// An operation's request, under its retry configuration.
        case operation(retryConfig: RetryConfig?)
        /// A walk's follow-up page: one send, no retry, as before the seam.
        case page
        /// Download hop 1 (SPEC §14): its own retry set, no redirect following.
        case download
    }

    public init(
        operation: OperationInfo,
        method: String,
        url: URL,
        headers: [String: String] = [:],
        body: RequestBody? = nil,
        idempotent: Bool,
        requestOptions: RequestOptions = .init(),
        retryPolicy: RetryConfig? = nil
    ) {
        // With no policy, the one the default stack gives this operation:
        // its behavior-model retry, or a download hop 1's own retry set and
        // redirect handling for `DownloadURL` and `ResolveDownloadURL` (SPEC §14).
        let isDownload = ["DownloadURL", "ResolveDownloadURL"].contains(operation.operation)
        self.init(
            operation: operation, method: method, url: url, headers: headers, body: body,
            idempotent: idempotent, requestOptions: requestOptions,
            kind: isDownload ? .download : .operation(retryConfig: retryPolicy ?? Metadata.retryConfig(for: operation.operation)))
        if isDownload, let retryPolicy {
            self.retryPolicy = Self.retryPolicy(kind: .operation(retryConfig: retryPolicy), idempotent: idempotent)
        }
    }

    package init(
        operation: OperationInfo,
        method: String,
        url: URL,
        headers: [String: String],
        body: RequestBody?,
        idempotent: Bool,
        requestOptions: RequestOptions,
        kind: Kind
    ) {
        self.operation = operation
        self.method = method
        self.url = url
        self.headers = headers
        self.body = body
        self.idempotent = idempotent
        self.requestOptions = requestOptions
        self.kind = kind
        self.retryPolicy = Self.retryPolicy(kind: kind, idempotent: idempotent)
    }

    /// The policy the default stack applies to a request of this kind.
    static func retryPolicy(kind: Kind, idempotent: Bool) -> RetryConfig {
        let base: RetryConfig
        switch kind {
        case .operation(let config): base = config ?? .default
        case .page: base = RetryConfig(maxAttempts: 1, baseDelayMs: RetryConfig.default.baseDelayMs,
                                       backoff: RetryConfig.default.backoff, retryOn: [])
        case .download: base = HTTPClient.downloadRetryPolicy
        }
        guard idempotent else {
            return RetryConfig(maxAttempts: 1, baseDelayMs: base.baseDelayMs, backoff: base.backoff, retryOn: base.retryOn)
        }
        return base
    }

    /// The value of a header, its name compared case-insensitively.
    public func header(_ name: String) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(name) == .orderedSame }?.value
    }
}

/// The final response an executor got (SPEC §13 "Request Executor").
public struct ExecutorResponse: Sendable {
    /// The final response's status, 200 to 599 (SPEC §13 "A final status,
    /// 200 to 599"): a 1xx is an interim response the HTTP stack consumes,
    /// and anything else is refused with `BasecampError.usage`.
    public let status: Int
    /// Response headers.
    public let headers: [String: String]
    /// The whole response body.
    public let body: Data
    /// Where the final response came from, when the executor followed a
    /// redirect. A walk validates its next link against this.
    public let url: URL?
    /// The executor's cache revalidated a stored response: it sent
    /// validators, the origin answered *this* request 304, and this is the
    /// stored 200 (SPEC §13 "Revalidated responses"). Not for a response the
    /// cache served as fresh without asking the origin, nor a cache-only
    /// answer: set wrongly, it hides a change. Read only on a GET answered
    /// 2xx, where `observe` counts it as the store's 304 and `onRequestEnd`
    /// reports it as `fromCache`. False by default, which costs only a redraw.
    public let notModified: Bool
    /// For a cache-only answer: the page-walk tag stored with the entry
    /// (SPEC §13 "Page walks") — the `PageWalk/tag` of the request that
    /// stored or last refreshed it, nil when that request carried none. An
    /// executor that keeps no tags leaves it nil, and `observePages` then
    /// shows the first page alone from the cache. Read only on a GET answered
    /// 2xx; an empty string is none.
    public let walkTag: String?

    public init(
        status: Int, headers: [String: String] = [:], body: Data = Data(), url: URL? = nil,
        notModified: Bool = false, walkTag: String? = nil
    ) {
        self.status = status
        self.headers = headers
        self.body = body
        self.url = url
        self.notModified = notModified
        self.walkTag = walkTag
    }
}

/// The typed outcomes an executor reports instead of a response.
public enum ExecutorError: Error, Sendable, Equatable {
    /// A cache-only read the executor cannot answer. Surfaces as
    /// `BasecampError/cacheMiss(message:httpStatus:)`, not retryable.
    case cacheMiss
    /// The executor gave up waiting. Surfaces as a retryable
    /// `BasecampError/network(message:cause:)`; the SDK never resends.
    case timedOut
}

/// A request body: bytes, a file, or a stream the sender opens (SPEC §13
/// "Bodies"). A file or stream body is never read into memory by the SDK.
public struct RequestBody: Sendable {
    /// Where the bytes come from.
    public enum Source: Sendable {
        case data(Data)
        case file(URL)
        /// Opened once per send: a retry, or a resend the HTTP stack asks for,
        /// calls it again, so it must return a fresh stream each time.
        case stream(open: @Sendable () throws -> InputStream)
    }

    /// The body's media type, sent as `Content-Type`.
    public let contentType: String
    /// Bytes, when known. Sent as `Content-Length` for a file or stream.
    public let length: Int64?
    /// Where the bytes come from.
    public let source: Source
    /// Upload progress, reported by whoever sends the body: `sent` bytes so
    /// far of `total` (the length, when known).
    public let onProgress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)?

    public init(
        contentType: String,
        length: Int64?,
        source: Source,
        onProgress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil
    ) {
        self.contentType = contentType
        self.length = length
        self.source = source
        self.onProgress = onProgress
    }

    /// A body held in memory.
    public static func data(
        _ data: Data, contentType: String,
        onProgress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil
    ) -> RequestBody {
        RequestBody(contentType: contentType, length: Int64(data.count), source: .data(data), onProgress: onProgress)
    }

    /// A body read from a local file as it is sent. The length is the file's
    /// size, read now; nil when the file cannot be inspected (sending it then
    /// fails as the transport reports).
    public static func file(
        _ url: URL, contentType: String,
        onProgress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil
    ) -> RequestBody {
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.int64Value
        return RequestBody(contentType: contentType, length: size, source: .file(url), onProgress: onProgress)
    }

    /// A body read from a stream as it is sent. `open` is called once per
    /// send and must return a fresh stream positioned at the start.
    public static func stream(
        contentType: String, length: Int64?,
        onProgress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil,
        open: @escaping @Sendable () throws -> InputStream
    ) -> RequestBody {
        RequestBody(contentType: contentType, length: length, source: .stream(open: open), onProgress: onProgress)
    }

    /// A fresh stream over the body, for an executor that sends streams.
    public func makeStream() throws -> InputStream {
        switch source {
        case .data(let data):
            return InputStream(data: data)
        case .file(let url):
            guard let stream = InputStream(url: url) else {
                throw BasecampError.usage(message: "Cannot open upload file: \(url.lastPathComponent)", hint: nil)
            }
            return stream
        case .stream(let open):
            return try open()
        }
    }

    /// The whole body in memory, for an executor whose HTTP stack takes only
    /// bytes. Reads a file or stream to its end.
    public func readAll() throws -> Data {
        if case .data(let data) = source { return data }
        let stream = try makeStream()
        stream.open()
        defer { stream.close() }
        var out = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let n = stream.read(&buffer, maxLength: buffer.count)
            if n < 0 { throw stream.streamError ?? BasecampError.usage(message: "Upload stream failed", hint: nil) }
            if n == 0 { break }
            out.append(buffer, count: n)
        }
        return out
    }
}

/// The SDK's own request stack as a `RequestExecutor`: auth injection, retry
/// (SPEC §7), the ETag cache (§17), caller headers and `configure` (§13), and
/// the `Transport` beneath it. A client built without an executor already
/// sends through exactly this stack; construct one to wrap it — to log, or to
/// route some operations to your own runtime — and hand the wrapper to
/// `BasecampClient/init(executor:userAgent:config:hooks:)`.
///
/// A client on a wrapped default executor treats it as an app executor: it
/// fires request hooks once per `execute` and refuses `configure`. Pass
/// `hooks` here to also observe the default stack's own attempts and retries.
/// A response its ETag cache answered with a 304 comes back with
/// `ExecutorResponse/notModified` set, so a wrapper that returns it
/// unchanged reports the revalidation; one that builds its own response
/// decides the flag for itself. Likewise a cache-only answer from that store
/// carries its page-walk tag (`ExecutorResponse/walkTag`), and the executor
/// stages page walks for its store (`PageWalkStaging`): a wrapper that wants
/// `observePages` to keep the last whole list forwards `beginWalk` and
/// `finishWalk` to it, and one that doesn't gets tagged writes, never a torn
/// list.
public final class DefaultExecutor: RequestExecutor, PageWalkStaging {
    package let httpClient: HTTPClient

    /// A default executor with a static access token.
    public convenience init(
        accessToken: String,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil,
        transport: (any Transport)? = nil
    ) {
        self.init(
            auth: BearerAuth(tokenProvider: StaticTokenProvider(accessToken)),
            userAgent: userAgent, config: config, hooks: hooks, transport: transport)
    }

    /// A default executor with a token provider.
    public convenience init(
        tokenProvider: any TokenProvider,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil,
        transport: (any Transport)? = nil
    ) {
        self.init(
            auth: BearerAuth(tokenProvider: tokenProvider),
            userAgent: userAgent, config: config, hooks: hooks, transport: transport)
    }

    /// A default executor with any authentication strategy.
    public init(
        auth: any AuthStrategy,
        userAgent: String,
        config: BasecampConfig = BasecampConfig(),
        hooks: (any BasecampHooks)? = nil,
        transport: (any Transport)? = nil
    ) {
        self.httpClient = HTTPClient(
            transport: transport ?? URLSessionTransport(),
            authStrategy: AppAuthStrategy(inner: auth),
            config: config.withUserAgent(userAgent),
            hooks: hooks ?? NoopHooks(),
            cache: config.enableCache ? ETagCache() : nil
        )
    }

    /// True when the stack beneath it is `URLSessionTransport`, whose session
    /// delegate reports bytes as they are sent. A custom `Transport` is not
    /// assumed to report progress.
    public var supportsUploadProgress: Bool { httpClient.supportsUploadProgress }

    public func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let (data, response): (Data, HTTPURLResponse)
        // A log of this execute's own: whether the store answered it with a
        // 304 rides out on the response, whatever log the caller runs under.
        let log = Revalidation()
        let walkTags = WalkTags()
        do {
            // No call's record either: whatever this stack captures goes into
            // its own client's jar, and says nothing of a call above it (an
            // app's Task started from a hook inherits that call's record).
            (data, response) = try await Revalidation.$current.withValue(log) {
                try await WalkTags.$current.withValue(walkTags) {
                    try await SentRequest.$current.withValue(nil) { try await httpClient.perform(request) }
                }
            }
        } catch let failure as AppAuthStrategy.Failure {
            // The app's auth strategy is the app's code: what it threw leaves
            // as it was thrown, as it does from a client with no executor
            // (SPEC §13 "The executor's own errors are the app's"). The client
            // then reads it by its shape like any executor's throw, so one
            // shaped like an outcome (URLError(.cannotLoadFromNetwork) on a
            // cache-only read) reads as that outcome.
            throw failure.error
        } catch BasecampError.cacheMiss(_, let status?) {
            // The origin's own answer to only-if-cached (a 504): returned as
            // the response it was, so the status survives to the caller's
            // cacheMiss, as any executor's 504 would.
            return ExecutorResponse(status: status, url: request.url)
        } catch {
            let isDownload: Bool = if case .download = request.kind { true } else { false }
            throw Self.typedOutcome(error, isDownload: isDownload)
        }
        var headers: [String: String] = [:]
        for (key, value) in response.allHeaderFields {
            if let key = key as? String, let value = value as? String { headers[key] = value }
        }
        return ExecutorResponse(
            status: response.statusCode, headers: headers, body: data, url: response.url,
            notModified: log.allNotModified, walkTag: walkTags.tag)
    }

    /// Begins a page walk on the store beneath (SPEC §13 "Page walks"); a
    /// no-op without one (`enableCache` off).
    public func beginWalk(_ id: String) async {
        await httpClient.pageWalkStaging?.beginWalk(id)
    }

    /// Finishes a page walk on the store beneath; a no-op without one.
    public func finishWalk(_ id: String, commit: Bool) async {
        await httpClient.pageWalkStaging?.finishWalk(id, commit: commit)
    }
}

extension DefaultExecutor {
    /// SPEC §13's typed executor outcomes: the default stack's cache miss
    /// and timeout leave `execute` as `ExecutorError.cacheMiss` and
    /// `ExecutorError.timedOut`, as any executor's would. Cancellation and a
    /// `BasecampError` pass through.
    ///
    /// Anything else is the default stack's own failure to send: a follow-up
    /// page's transport error (projected, but not wrapped, so the executor-less
    /// client sees it as before). (The auth strategy's throw never reaches
    /// here: `execute` passes it through as the app's.) A client passes an
    /// executor's error through unchanged (SPEC §13 "The executor's own errors
    /// are the app's"), so the default executor speaks the SDK's vocabulary
    /// itself: `network`, its cause projected (§9), as the client rendered it
    /// before. A wrapper that forwards here, to log or route, sees the same.
    static func typedOutcome(_ error: any Error, isDownload: Bool = false) -> any Error {
        if case .cacheMiss? = error as? BasecampError { return ExecutorError.cacheMiss }
        if isTimeout(error) { return ExecutorError.timedOut }
        // A transport's own typed outcome is already the executor's verdict.
        if error is ExecutorError || error is BasecampError || HTTPClient.isCancellation(error) { return error }
        if isDownload { return HTTPClient.projectedDownloadError(error, message: "Network error") }
        return BasecampError.network(message: "Network error", cause: HTTPClient.projectedTransportError(error))
    }

    private static func isTimeout(_ error: any Error) -> Bool {
        if (error as? URLError)?.code == .timedOut { return true }
        if case .network(_, let cause?)? = error as? BasecampError { return isTimeout(cause) }
        return false
    }
}

/// The app's auth strategy as `DefaultExecutor` runs it. What it throws is
/// the app's own error, not a failure to send, so it is marked on its way
/// out of the stack and leaves `execute` unchanged rather than as `network`.
/// A `BasecampError` and cancellation keep their own meaning, unmarked: a
/// `BasecampError` shaped like a timeout reads as `ExecutorError.timedOut`,
/// as SPEC §13 has an error shaped like an outcome read as that outcome.
/// The mark lives on the thrown value for one `execute`, never on the error.
struct AppAuthStrategy: AuthStrategy {
    struct Failure: Error, @unchecked Sendable {
        let error: any Error
    }

    let inner: any AuthStrategy

    func authenticate(_ request: inout URLRequest) async throws {
        do {
            try await inner.authenticate(&request)
        } catch let error where error is BasecampError || HTTPClient.isCancellation(error) {
            throw error
        } catch {
            throw Failure(error: error)
        }
    }
}

/// The auth strategy of a client built on an app executor: it never sends an
/// authenticated request itself, so reaching this is a bug, and fails loudly.
struct ExecutorOwnsAuth: AuthStrategy {
    func authenticate(_ request: inout URLRequest) async throws {
        throw BasecampError.usage(
            message: "This client sends API requests through its RequestExecutor, which authenticates them",
            hint: nil)
    }
}
