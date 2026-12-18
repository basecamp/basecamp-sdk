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
/// live; once none is (15 s after the write, or the server's
/// `Freshness: invalid`), nothing can confirm it.
public struct NotConfirmedError: Error, Sendable, Equatable, LocalizedError, CustomStringConvertible {
    /// What the server said about the read.
    public enum Freshness: String, Sendable, Equatable {
        /// What it read does not yet reflect every write the tokens name.
        case stale
        /// It could read none of the tokens (expired, unreadable).
        case invalid
        /// No answer: a server from before tokens, an error while it checked,
        /// no live token to send, or a cache-only read.
        case unknown
    }

    /// What the server said: `stale`, `invalid` or `unknown`.
    public let freshness: Freshness
    /// The response's HTTP status (a 2xx, or 200 for a stored answer).
    public let httpStatus: Int

    public init(freshness: Freshness, httpStatus: Int) {
        self.freshness = freshness
        self.httpStatus = httpStatus
    }

    /// Never: a resend can only be read again, and the caller decides that.
    public var isRetryable: Bool { false }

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
        let index: Int
    }

    private let lock = NSLock()
    private var entries: [Entry] = []
    private var received = 0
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

    /// Adds a token received outside the SDK, as if it arrived now. It
    /// supersedes nothing, since nothing says what it covers. A value outside
    /// the token grammar (1 to 512 of `A-Z a-z 0-9 . _ -`) is refused with
    /// `BasecampError.usage`.
    public func absorb(_ token: String) throws {
        guard Self.isToken(token) else {
            throw BasecampError.usage(
                message: "Not a Fresh-After token: 1 to \(Self.maxTokenLength) characters of A-Z, a-z, 0-9, '.', '_' or '-'",
                hint: nil)
        }
        lock.withLock { add(token, supersedingBelow: nil) }
    }

    /// Drops every token.
    public func clear() {
        lock.withLock { entries.removeAll() }
    }

    // MARK: SDK internals

    /// How many tokens the jar has ever received: a request stamps this when
    /// it is built, and its own token supersedes everything received before.
    package var receivedCount: Int {
        lock.withLock { received }
    }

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
    /// token, from a request built when the jar had received `builtAt`.
    package func capture(_ value: String?, builtAt: Int) {
        guard let value, Self.isToken(value) else { return }
        lock.withLock { add(value, supersedingBelow: builtAt) }
    }

    /// Drops the entries a read carried that the server answered
    /// `Freshness: invalid`.
    package func drop(_ tokens: [String]) {
        let dropped = Set(tokens)
        guard !dropped.isEmpty else { return }
        lock.withLock { entries.removeAll { dropped.contains($0.token) } }
    }

    /// Replaces the clock, for tests that move time.
    package func setClock(_ clock: @escaping @Sendable () -> UInt64) {
        lock.withLock { self.clock = clock }
    }

    /// The capture rule, under the lock: drop what the new token's request
    /// covered (every entry received before it was built) and any equal
    /// token, add it, keep the newest four.
    private func add(_ token: String, supersedingBelow builtAt: Int?) {
        if let builtAt { entries.removeAll { $0.index < builtAt } }
        entries.removeAll { $0.token == token }
        entries.append(Entry(token: token, receivedAt: clock(), index: received))
        received += 1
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

/// The operations a server confirmed honour `Idempotency-Key` for one client
/// (and its account clients), for the client's lifetime. A POST of one of
/// them is retry-eligible (SPEC §7 Gate 2).
package final class IdempotencyConfirmations: @unchecked Sendable {
    private let lock = NSLock()
    private var operations: Set<String> = []

    package init() {}

    package func contains(_ operation: String) -> Bool {
        lock.withLock { operations.contains(operation) }
    }

    package func insert(_ operation: String) {
        lock.withLock { _ = operations.insert(operation) }
    }
}

/// The `Idempotency-Key` field (draft-ietf-httpapi-idempotency-key-header).
enum IdempotencyKey {
    static let headerName = "Idempotency-Key"
    static let honoredHeaderName = "Idempotency-Key-Honored"

    /// A new key: a lowercase random UUID as a structured-field string.
    static func mint() -> String {
        "\"\(UUID().uuidString.lowercased())\""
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

    /// Whether a response confirms the server honoured `sent`: an exact echo,
    /// or `Idempotency-Key-Honored: ?1`.
    static func confirms(sent: String, by response: HTTPURLResponse) -> Bool {
        response.value(forHTTPHeaderField: headerName) == sent
            || response.value(forHTTPHeaderField: honoredHeaderName) == "?1"
    }
}

// MARK: - The client side of both (SPEC §13)

extension HTTPClient {
    static let freshAfterHeader = "Fresh-After"
    static let freshnessHeader = "Freshness"

    /// Reads a response through the client's executor: captures its token,
    /// drops the tokens a read answered `Freshness: invalid` carried, records
    /// a confirmed idempotency key, and fails a `require` read the server did
    /// not confirm. Runs on every response, whatever its status, before
    /// anything decodes or maps it. The first three read only a response
    /// from the API origin (SPEC §13 "Capture", "Confirmation"); download
    /// hop 2 never comes through here at all.
    func settleConsistency(_ request: ExecutorRequest, _ response: HTTPURLResponse) throws {
        let method = request.method.uppercased()
        let isRead = method == "GET" || method == "HEAD"
        // A cache-only answer came from a store, never from the origin: it
        // captures nothing, and it confirms nothing.
        let cacheOnly = method == "GET" && request.requestOptions[CachePolicy.Key.self] == .cacheOnly
        // Only the API origin's answers count: the origin tokens are sent to.
        // Judged by the URL that answered (a redirect followed off the
        // origin answers from there), not by the call's.
        let answeredBy = (response.url ?? request.url).absoluteString
        let onOrigin = isSameOrigin(answeredBy, apiBaseURL)
        if !cacheOnly, onOrigin {
            freshAfter.capture(
                response.value(forHTTPHeaderField: Self.freshAfterHeader),
                builtAt: request.freshAfterBuiltAt ?? freshAfter.receivedCount)
            if isRead, response.value(forHTTPHeaderField: Self.freshnessHeader) == "invalid",
               let sent = request.header(Self.freshAfterHeader) {
                freshAfter.drop(sent.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) })
            }
            if let key = request.header(IdempotencyKey.headerName),
               IdempotencyKey.confirms(sent: key, by: response) {
                idempotencyConfirmations.insert(request.operation.operation)
            }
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
        case "invalid": throw NotConfirmedError(freshness: .invalid, httpStatus: response.statusCode)
        default: throw NotConfirmedError(freshness: .unknown, httpStatus: response.statusCode)
        }
    }

    /// Whether a response is one the ETag store must not keep: a 2xx (or a
    /// 304's merge) the server marked `Freshness: stale`.
    static func isStale(_ response: HTTPURLResponse) -> Bool {
        response.value(forHTTPHeaderField: freshnessHeader) == "stale"
    }

    /// A 409 to a keyed POST that itself confirms the key: the server saying
    /// the first attempt is still running, retried like a 503 on a call that
    /// is retry-eligible (SPEC §13 "Idempotency Keys").
    static func isConfirmingConflict(_ response: HTTPURLResponse, to request: URLRequest) -> Bool {
        guard response.statusCode == 409, request.httpMethod?.uppercased() == "POST",
              let key = request.value(forHTTPHeaderField: IdempotencyKey.headerName) else { return false }
        return IdempotencyKey.confirms(sent: key, by: response)
    }
}
