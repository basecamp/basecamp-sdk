import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// MARK: - Read-your-writes tokens (SPEC §13 "Read-Your-Writes Tokens")

/// How one call uses the client's read-your-writes tokens (SPEC §13
/// "Read-Your-Writes Tokens"). Set it under ``FreshnessMode/Key``:
///
/// ```swift
/// let todo = try await account.todos.get(
///     todoId: 1, requestOptions: .init().with(FreshnessMode.Key.self, .require))
/// ```
///
/// Only GET and HEAD read it; it changes nothing on any other method.
public enum FreshnessMode: Sendable, Equatable {
    /// The default: the client's live tokens ride on the read, and the
    /// server's `Freshness` answer changes nothing about the call.
    case automatic
    /// The tokens ride on the read, and a successful answer that the server
    /// did not mark `Freshness: fresh` fails with ``NotConfirmedError``. Never
    /// resent. Every page of a walk must be fresh. A cache-only read always
    /// fails, since a store cannot confirm a write. Against a server that sends
    /// no tokens this always fails: it is opt-in for that reason.
    case require
    /// No tokens ride on the read (a background poller that does not need its
    /// reads confirmed). Tokens are still captured from the response.
    case omit

    /// The request-options key the SDK reads the mode from.
    public enum Key: RequestOptionKey {
        public typealias Value = FreshnessMode
    }
}

/// A read under ``FreshnessMode/require`` that the server did not confirm
/// reflects the client's writes (SPEC §13 "Read-Your-Writes Tokens").
///
/// A separate type rather than a `BasecampError` case, so an exhaustive
/// `switch` over `BasecampError` still compiles. Never retryable: keep the
/// write's pending state, and read again with `require` while a token is
/// live; once none is (15 s after the write), nothing can confirm it.
public struct NotConfirmedError: Error, Sendable, Equatable, LocalizedError, CustomStringConvertible {
    /// What the server said about the read.
    public enum Freshness: String, Sendable, Equatable {
        /// What it read does not yet reflect every write the tokens name.
        case stale
        /// No answer it recognises: a server from before tokens, an error
        /// while it checked, no live token to send, any other value, or a
        /// cache-only read.
        case unknown
    }

    /// What the server said: `stale` or `unknown`.
    public let freshness: Freshness
    /// The response's HTTP status (a 2xx, or 200 for a stored answer).
    public let httpStatus: Int

    public init(freshness: Freshness, httpStatus: Int) {
        self.freshness = freshness
        self.httpStatus = httpStatus
    }

    /// Never: a resend can only be read again, and the caller decides that.
    public var isRetryable: Bool { false }

    /// Exit code for CLI applications: 7, `api_error`'s, as on every SDK
    /// with exit codes (SPEC §13 "Read-Your-Writes Tokens").
    public var exitCode: Int { 7 }

    public var description: String {
        "The read was not confirmed fresh (Freshness: \(freshness.rawValue), HTTP \(httpStatus))"
    }

    public var errorDescription: String? { description }
}

/// A client's read-your-writes tokens (SPEC §13 "Read-Your-Writes Tokens"):
/// what its writes earned, sent back on its reads so the server answers them
/// from data that reflects those writes. One per `BasecampClient`, shared by
/// its account clients; in memory only, and safe from any task or thread.
///
/// The SDK fills and reads it on its own. The handle is for traffic the SDK
/// does not send: an app's own networking, a web view handed a token, a CLI
/// carrying one across processes.
public final class FreshAfterJar: @unchecked Sendable {
    /// `FRESH_AFTER_TTL`: how long a token stays live after it arrives.
    static let ttlNanoseconds: UInt64 = 15_000_000_000
    /// `FRESH_AFTER_MAX_TOKENS`.
    static let maxTokens = 4
    /// `FRESH_AFTER_MAX_TOKEN_LENGTH`.
    static let maxTokenLength = 512
    /// `FRESH_AFTER_MAX_HEADER_BYTES`.
    static let maxHeaderBytes = 2_048

    private struct Entry {
        let token: String
        let receivedAt: UInt64
    }

    private let lock = NSLock()
    private var entries: [Entry] = []
    private var clock: @Sendable () -> UInt64

    package init(clock: @escaping @Sendable () -> UInt64 = FreshAfterJar.monotonicNanoseconds) {
        self.clock = clock
    }

    /// The live tokens, oldest first.
    public func tokens() -> [String] {
        lock.withLock {
            pruneExpired()
            return entries.map(\.token)
        }
    }

    /// Adds a token received outside the SDK, as if it arrived now. A value
    /// outside the token grammar (1 to 512 of `A-Z a-z 0-9 . _ -`) is refused with
    /// `BasecampError.usage`.
    public func absorb(_ token: String) throws {
        guard Self.isToken(token) else {
            throw BasecampError.usage(
                message: "Not a Fresh-After token: 1 to \(Self.maxTokenLength) characters of A-Z, a-z, 0-9, '.', '_' or '-'",
                hint: nil)
        }
        lock.withLock { add(token) }
    }

    /// Drops every token.
    public func clear() {
        lock.withLock { entries.removeAll() }
    }

    // MARK: SDK internals

    /// The request `Fresh-After`: the live tokens, oldest first, joined by
    /// `", "`, the oldest left off until it fits in 2,048 bytes. Nil with no
    /// live token.
    package func requestHeader() -> String? {
        var live = tokens()
        while !live.isEmpty {
            let joined = live.joined(separator: ", ")
            if joined.utf8.count <= Self.maxHeaderBytes { return joined }
            live.removeFirst()
        }
        return nil
    }

    /// Captures a response's `Fresh-After`, when its whole value is one
    /// token.
    package func capture(_ value: String?) {
        guard let value, Self.isToken(value) else { return }
        lock.withLock { add(value) }
    }

    /// Replaces the clock, for tests that move time.
    package func setClock(_ clock: @escaping @Sendable () -> UInt64) {
        lock.withLock { self.clock = clock }
    }

    /// The capture rule, under the lock: drop any equal token, add it, keep
    /// the newest four. A newer token never replaces an older one: a token
    /// names only the writes its minting primary had made, so after a
    /// failover it need not cover a write an older token names.
    private func add(_ token: String) {
        entries.removeAll { $0.token == token }
        entries.append(Entry(token: token, receivedAt: clock()))
        while entries.count > Self.maxTokens { entries.removeFirst() }
    }

    private func pruneExpired() {
        let now = clock()
        entries.removeAll { now &- $0.receivedAt >= Self.ttlNanoseconds || now < $0.receivedAt }
    }

    /// One whole token: 1 to 512 characters of `[A-Za-z0-9._-]`.
    static func isToken(_ value: String) -> Bool {
        let scalars = value.unicodeScalars
        guard (1...maxTokenLength).contains(scalars.count) else { return false }
        return scalars.allSatisfy { scalar in
            switch scalar {
            case "a"..."z", "A"..."Z", "0"..."9", ".", "_", "-": true
            default: false
            }
        }
    }

    /// A monotonic clock that keeps counting while the device sleeps, so a
    /// token expires on the server's schedule.
    @Sendable package static func monotonicNanoseconds() -> UInt64 {
        #if canImport(Darwin)
        return clock_gettime_nsec_np(CLOCK_MONOTONIC)
        #else
        var spec = timespec()
        clock_gettime(CLOCK_BOOTTIME, &spec)
        return UInt64(spec.tv_sec) * 1_000_000_000 + UInt64(spec.tv_nsec)
        #endif
    }
}

// MARK: - Idempotency keys (SPEC §13 "Idempotency Keys")

/// A create whose outcome the server could not tell: an earlier attempt under
/// the same `Idempotency-Key` may or may not have created it (SPEC §13
/// "Idempotency Keys"). The server answered 409 `idempotency_outcome_unknown`
/// or `idempotency_unreplayable`, or 410 `idempotency_key_expired`.
///
/// A separate type rather than a `BasecampError` case, so an exhaustive
/// `switch` over `BasecampError` still compiles. Never retryable: check
/// whether the create happened, or resend it under ``idempotencyKey``, which
/// a server that still holds the key answers with what it created.
public struct OutcomeUnknownError: Error, Sendable, Equatable, LocalizedError, CustomStringConvertible {
    /// The `Idempotency-Key` the request sent, exactly as sent.
    public let idempotencyKey: String
    /// The refusal's HTTP status: 409 or 410.
    public let httpStatus: Int
    /// The server's message, or a default.
    public let message: String
    /// The response's `X-Request-Id`, when it had one.
    public let requestId: String?

    public init(idempotencyKey: String, httpStatus: Int, message: String? = nil, requestId: String? = nil) {
        self.idempotencyKey = idempotencyKey
        self.httpStatus = httpStatus
        self.message = message ?? "The create may or may not have happened"
        self.requestId = requestId
    }

    /// The error's code: `outcome_unknown`.
    public var code: String { "outcome_unknown" }

    /// Never: a blind resend may create twice.
    public var isRetryable: Bool { false }

    /// Exit code for CLI applications: 7, as on every SDK with exit codes.
    public var exitCode: Int { 7 }

    /// What to do about it.
    public var hint: String { "Check whether it happened, or resend it under the same Idempotency-Key" }

    public var description: String { "\(message) (HTTP \(httpStatus), Idempotency-Key \(idempotencyKey))" }

    public var errorDescription: String? { description }
}

/// What a client knows about its API origin's handling of `Idempotency-Key`
/// (SPEC §13 "Support, per origin"): unknown until a response says, for the
/// client's lifetime, shared by its account clients, never persisted.
package final class IdempotencySupport: @unchecked Sendable {
    package enum State: Sendable, Equatable {
        case unknown, honoured, notHonoured
    }

    private let lock = NSLock()
    private var current: State = .unknown

    package init() {}

    package var state: State { lock.withLock { current } }
    package var isHonoured: Bool { state == .honoured }
    package var isUnknown: Bool { state == .unknown }

    /// Reads one API-origin response: `Idempotency-Key-Honored: ?1`, at any
    /// status, makes the origin honoured; a 2xx without it makes it not
    /// honoured. Nothing else changes it. A 200 the store made of a 304
    /// (`revalidated`) replays an old response's headers, so it withdraws
    /// nothing.
    package func observe(status: Int, honoredHeader: String?, revalidated: Bool = false) {
        if IdempotencyKey.advertises(honoredHeader) {
            lock.withLock { current = .honoured }
        } else if (200...299).contains(status), !revalidated {
            lock.withLock { current = .notHonoured }
        }
    }
}

/// What a call's last attempt actually sent, after `configure`, recorded by
/// the client's own stack for the call that reads it: whether the request was
/// cache-only (settlement judges the request as sent, not as built). Its
/// `Idempotency-Key` needs no record: `configure` may not touch it, so every
/// attempt sends the one the request was built with.
final class SentRequest: @unchecked Sendable {
    @TaskLocal static var current: SentRequest?

    private let lock = NSLock()
    private var onlyIfCached = false

    /// Whether `request`, as prepared after `configure`, is a read carrying
    /// `Cache-Control: only-if-cached`, recorded as the call's last attempt.
    /// The one place an attempt's cache-only is judged: its token capture,
    /// support observation and the call's settlement all read this answer.
    /// Only a GET or HEAD can be answered by a store: a write carrying the
    /// header still reaches the origin, whose token and word on key support
    /// count. The header itself goes out as the caller left it.
    static func cacheOnly(_ request: URLRequest) -> Bool {
        let cacheOnly = HTTPClient.isRead(request.httpMethod ?? "GET")
            && BasecampError.directivesIncludeOnlyIfCached(request.value(forHTTPHeaderField: "Cache-Control"))
        if let current { current.lock.withLock { current.onlyIfCached = cacheOnly } }
        return cacheOnly
    }

    var wasCacheOnly: Bool { lock.withLock { onlyIfCached } }

    private var tokenCaptured = false

    /// Records that the client's own stack captured an attempt's
    /// `Fresh-After` for this call (`captureAttempt`), so settlement does not
    /// capture the same response a second time.
    static func markCaptured() {
        guard let current else { return }
        current.lock.withLock { current.tokenCaptured = true }
    }

    /// Whether an attempt's response was already captured beneath.
    var wasCaptured: Bool { lock.withLock { tokenCaptured } }
}

/// Marks the probe's request options: the ETag store steps aside for it, so
/// the probe neither answers from nor writes to it.
enum IdempotencyProbeMark: RequestOptionKey {
    typealias Value = Bool
}

/// The `Idempotency-Key` field (draft-ietf-httpapi-idempotency-key-header).
enum IdempotencyKey {
    static let headerName = "Idempotency-Key"
    static let honoredHeaderName = "Idempotency-Key-Honored"

    /// A new key: a lowercase version 7 UUID (RFC 9562) as a structured-field
    /// string, the UUID between double quotes. Its first 48 bits are `now` in
    /// Unix milliseconds; then the version, 12 random bits, the variant and
    /// 62 more random bits, all from `random`.
    static func mint(now: Date = Date(), random: (inout [UInt8]) -> Void = fillRandom) -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        var rest = [UInt8](repeating: 0, count: 10)
        random(&rest)
        bytes.replaceSubrange(6..<16, with: rest)
        var ms = UInt64(max(0, (now.timeIntervalSince1970 * 1000).rounded(.down)))
        for i in stride(from: 5, through: 0, by: -1) {
            bytes[i] = UInt8(truncatingIfNeeded: ms)
            ms >>= 8
        }
        bytes[6] = bytes[6] & 0x0F | 0x70
        bytes[8] = bytes[8] & 0x3F | 0x80
        let hex = bytes.map { String(format: "%02x", $0) }.joined()
        let h = Array(hex)
        func part(_ range: Range<Int>) -> String { String(h[range]) }
        return "\"\(part(0..<8))-\(part(8..<12))-\(part(12..<16))-\(part(16..<20))-\(part(20..<32))\""
    }

    /// The system's cryptographically secure generator.
    static func fillRandom(_ bytes: inout [UInt8]) {
        var generator = SystemRandomNumberGenerator()
        for i in bytes.indices { bytes[i] = generator.next() }
    }

    /// The longest caller key sent: 255 characters between a pair of quotes.
    static let maxCallerKeyLength = 257

    /// Whether a header can carry `value` as a key: 1 to 257 characters, all
    /// from 0x20 to 0x7E. Bare or quoted alike: a caller's key is sent as
    /// given, never quoted or unquoted (SPEC §13 "Idempotency Keys").
    static func isValid(_ value: String) -> Bool {
        let scalars = value.unicodeScalars
        return (1...maxCallerKeyLength).contains(scalars.count)
            && scalars.allSatisfy { (0x20...0x7E).contains($0.value) }
    }

    /// The caller's `Idempotency-Key`, matched case-insensitively.
    static func callerKey(_ headers: [String: String]) -> String? {
        headers.first { $0.key.caseInsensitiveCompare(headerName) == .orderedSame }?.value
    }

    /// Refuses, before anything is sent, a caller key no header can carry as
    /// a key: empty, over 257 characters, or holding a character outside
    /// 0x20–0x7E. Anything else is the caller's to choose.
    static func validate(_ headers: [String: String]) throws {
        guard let key = callerKey(headers), !isValid(key) else { return }
        throw BasecampError.usage(
            message: "Idempotency-Key must be 1 to \(maxCallerKeyLength) printable ASCII characters (0x20-0x7E)",
            hint: nil)
    }

    /// Whether `Idempotency-Key-Honored` says `?1`, the structured-field true.
    static func advertises(_ value: String?) -> Bool {
        value?.trimmingCharacters(in: .whitespaces) == "?1"
    }

    // Refusal codes a server that honours keys answers with (SPEC §13 "Refusals").
    static let inProgress = "idempotency_in_progress"
    static let outcomeUnknown = "idempotency_outcome_unknown"
    static let unreplayable = "idempotency_unreplayable"
    static let keyExpired = "idempotency_key_expired"
    static let unsupported = "idempotency_unsupported"

    /// The top-level `code` string of an error body (SPEC §6), or nil.
    static func errorCode(_ data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return object["code"] as? String
    }

    /// The outcome-unknown error a keyed POST's refusal maps to, or nil for
    /// any other answer.
    static func outcomeUnknown(status: Int, data: Data, key: String, requestId: String?) -> OutcomeUnknownError? {
        let code = errorCode(data)
        switch (status, code) {
        case (409, outcomeUnknown?), (409, unreplayable?), (410, keyExpired?):
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["error"] as? String
            return OutcomeUnknownError(
                idempotencyKey: key, httpStatus: status,
                message: message.flatMap { $0.isEmpty ? nil : BasecampError.truncate($0) }, requestId: requestId)
        default:
            return nil
        }
    }

    /// Whether a transport failure lost the response: the request may have
    /// been sent, so the server may have committed it. A status never
    /// qualifies; it is the server's answer. A failure to connect (no host, no route,
    /// refused, offline) sent nothing; cancellation is the caller's.
    static func isAmbiguous(transportError error: any Error) -> Bool {
        if HTTPClient.isCancellation(error) { return false }
        var current: (any Error)? = error
        for _ in 0..<8 {
            guard let error = current else { break }
            if let urlError = error as? URLError {
                return !notSentCodes.contains(urlError.code)
            }
            if case .network(_, let cause)? = error as? BasecampError {
                current = cause
                continue
            }
            break
        }
        return true
    }

    /// URLSession's failures before any byte of the request left.
    private static let notSentCodes: Set<URLError.Code> = [
        .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost, .notConnectedToInternet,
    ]
}

// MARK: - The client side of both (SPEC §13)

extension HTTPClient {
    static let freshAfterHeader = "Fresh-After"
    static let freshnessHeader = "Freshness"

    /// Reads a response through the client's executor: captures its token,
    /// and fails a `require` read the server did not confirm. Runs on every
    /// response, whatever its status, before anything decodes or maps it. The
    /// capture reads only a response from the API origin (SPEC §13
    /// "Capture"); download hop 2 never comes through here at all. Support
    /// for `Idempotency-Key` is read per attempt, beneath (`observeSupport`).
    func settleConsistency(
        _ request: ExecutorRequest, _ response: HTTPURLResponse, sentCacheOnly: Bool = false, captured: Bool = false
    ) throws {
        let method = request.method.uppercased()
        let isRead = method == "GET" || method == "HEAD"
        // A cache-only answer came from a store, never from the origin: it
        // captures nothing, and it confirms nothing. A caller's own
        // only-if-cached keeps the read off the origin as surely as the
        // policy does, and so does one configure added (`sentCacheOnly`,
        // the request as the last attempt sent it).
        let cacheOnly = isRead && sentCacheOnly || Self.isCacheOnly(request)
        // Only the API origin's answers count: the origin tokens are sent to.
        // Judged by the URL that answered (a redirect followed off the
        // origin answers from there), not by the call's.
        let answeredBy = (response.url ?? request.url).absoluteString
        let onOrigin = isSameOrigin(answeredBy, apiBaseURL)
        // Each response is captured once: where the default stack already
        // captured it per attempt (`captured`), capturing it again here would
        // move its token past a newer write's and could evict that one from
        // the jar. Here is the one capture of an app executor's answer and a
        // follow-up page's.
        if !cacheOnly, onOrigin, !captured {
            freshAfter.capture(response.value(forHTTPHeaderField: Self.freshAfterHeader))
        }
        guard isRead, request.requestOptions[FreshnessMode.Key.self] == .require,
              (200...299).contains(response.statusCode) else { return }
        // A store cannot confirm a write, and another origin's Freshness
        // speaks for nothing the tokens name.
        if cacheOnly || !onOrigin {
            throw NotConfirmedError(freshness: .unknown, httpStatus: response.statusCode)
        }
        switch response.value(forHTTPHeaderField: Self.freshnessHeader) {
        case "fresh": return
        case "stale": throw NotConfirmedError(freshness: .stale, httpStatus: response.statusCode)
        default: throw NotConfirmedError(freshness: .unknown, httpStatus: response.statusCode)
        }
    }

    /// Whether a request, as built, is a cache-only read: a GET under the
    /// cacheOnly policy, or a read carrying the caller's `Cache-Control:
    /// only-if-cached`. Its answer comes from a store, so it is neither
    /// captured, confirmed, nor read for key support. One configure adds is
    /// read off the request as sent (`SentRequest.cacheOnly`).
    static func isCacheOnly(_ request: ExecutorRequest) -> Bool {
        guard isRead(request.method) else { return false }
        return request.method.uppercased() == "GET" && request.requestOptions[CachePolicy.Key.self] == .cacheOnly
            || BasecampError.carriesOnlyIfCached(request.headers)
    }

    /// Whether a method is a read, the only kind a store can answer: GET or
    /// HEAD. Every cache-only judgment of a request goes through it.
    static func isRead(_ method: String) -> Bool {
        let method = method.uppercased()
        return method == "GET" || method == "HEAD"
    }

    /// Whether a response is one the ETag store must not keep: a 2xx (or a
    /// 304's merge) the server marked `Freshness: stale`.
    static func isStale(_ response: HTTPURLResponse) -> Bool {
        response.value(forHTTPHeaderField: freshnessHeader) == "stale"
    }

    /// Captures one attempt's `Fresh-After` on the client's own stack, when
    /// the API origin answered it (SPEC §13 "Capture": every response
    /// received, whatever its status), so a retried write keeps a token its
    /// failed attempt earned. Never the probe's, nor a cache-only answer's;
    /// `require` is still judged once, on the final response.
    func captureAttempt(_ response: HTTPURLResponse, requestURL: URL, requestOptions: RequestOptions) {
        guard requestOptions[IdempotencyProbeMark.self] != true,
              isSameOrigin((response.url ?? requestURL).absoluteString, apiBaseURL) else { return }
        freshAfter.capture(response.value(forHTTPHeaderField: Self.freshAfterHeader))
        SentRequest.markCaptured()
    }

    /// Reads one response's word on `Idempotency-Key` support, when it came
    /// from the API origin (SPEC §13 "Support, per origin"). Every attempt's
    /// raw response passes through here, before the store turns a 304 into
    /// a 200, so a retry decision reads what the attempt before it said.
    func observeSupport(_ response: HTTPURLResponse, requestURL: URL, revalidated: Bool = false) {
        guard isSameOrigin((response.url ?? requestURL).absoluteString, apiBaseURL) else { return }
        idempotencySupport.observe(
            status: response.statusCode,
            honoredHeader: response.value(forHTTPHeaderField: IdempotencyKey.honoredHeaderName),
            revalidated: revalidated)
    }

    /// Sends the one probe a keyed create's ambiguous failure earns while its
    /// origin's support is unknown (SPEC §13 "Probe on ambiguity"): the
    /// generated `GetMyProfile` request on the create's account, through this
    /// client's own stack, once, with no `Fresh-After`, none of the call's
    /// options or key, and no store. Only what its response says about
    /// support counts (`observeSupport`, per attempt); its body, status and
    /// any failure are discarded, and no token it carries is captured.
    func probeIdempotencySupport(after createURL: URL) async {
        guard appExecutor == nil, let account = accountSegment(of: createURL) else { return }
        let probe = Metadata.idempotencyProbe
        let base = apiBaseURL.hasSuffix("/") ? String(apiBaseURL.dropLast()) : apiBaseURL
        let declared = Metadata.retryConfig(for: probe.info.operation) ?? .default
        let once = RetryConfig(
            maxAttempts: 1, baseDelayMs: declared.baseDelayMs, backoff: declared.backoff, retryOn: declared.retryOn)
        let options = RequestOptions()
            .with(FreshnessMode.Key.self, .omit)
            .with(IdempotencyProbeMark.self, true)
        guard let request = try? makeRequest(
            probe.info, method: probe.method, url: base + "/" + account + probe.path,
            idempotent: false, requestOptions: options, kind: .operation(retryConfig: once))
        else { return }
        _ = try? await perform(request)
    }

    /// The account a request on the API origin addresses: the first path
    /// segment after the origin's own path, when it is a number.
    func accountSegment(of url: URL) -> String? {
        guard isSameOrigin(url.absoluteString, apiBaseURL), let base = URL(string: apiBaseURL) else { return nil }
        let basePath = base.path.hasSuffix("/") ? String(base.path.dropLast()) : base.path
        let path = url.path
        guard path.hasPrefix(basePath + "/") else { return nil }
        let account = path.dropFirst(basePath.count + 1).prefix { $0 != "/" }
        return !account.isEmpty && account.allSatisfy(\.isASCII) && account.allSatisfy(\.isNumber) ? String(account) : nil
    }

    /// The request an app executor gets: a keyed create's retries are the
    /// executor's, so it is no longer one to this client's stack, and a
    /// read's tokens go out as given.
    static func unkeyed(_ request: ExecutorRequest) -> ExecutorRequest {
        var request = request
        request.keyedCreate = false
        request.liveTokens = nil
        return request
    }

    /// A 409 to a keyed POST whose error body says `idempotency_in_progress`:
    /// the first attempt is still running, retried like a 503, its
    /// `Retry-After` honoured. Any other 409 is final.
    static func isInProgress(_ response: HTTPURLResponse, data: Data, to request: URLRequest) -> Bool {
        response.statusCode == 409 && request.httpMethod?.uppercased() == "POST"
            && request.value(forHTTPHeaderField: IdempotencyKey.headerName) != nil
            && IdempotencyKey.errorCode(data) == IdempotencyKey.inProgress
    }
}
