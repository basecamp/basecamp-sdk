import Foundation

/// How one call uses the response cache (SPEC §17 "Cache Policy").
///
/// Set it under ``CachePolicy/Key``, the one ``RequestOptions`` value key the
/// SDK reads:
///
/// ```swift
/// let todo = try await account.todos.get(
///     todoId: 1, requestOptions: .init().with(CachePolicy.Key.self, .cacheOnly))
/// ```
///
/// Each value means what the matching HTTP request directive means (RFC 9111
/// §5.2.1), one request wide, and affects only GETs. Cached-then-fresh is not a
/// policy: it is two reads, which ``BasecampClient/observe(requestOptions:_:)``
/// composes.
///
/// With no store configured, the SDK sends the directive as
/// `Cache-Control` (before the caller's headers, so a caller `Cache-Control`
/// replaces it), and the transport receives the key with the rest of the
/// options, so an HTTP cache underneath (URLCache, say) can honour it.
public enum CachePolicy: Sendable, Equatable {
    /// Revalidate: send the stored validators; a 304 is answered from the store.
    case `default`
    /// Answer from the store without sending anything; nothing stored throws
    /// `BasecampError.cacheMiss`. HTTP's `only-if-cached`.
    case cacheOnly
    /// Send no validators and store what comes back. HTTP's `no-cache`.
    case networkOnly

    /// The request-options key the SDK reads the policy from.
    public enum Key: RequestOptionKey {
        public typealias Value = CachePolicy
    }

    /// The `Cache-Control` request directive this policy means, if any.
    var directive: String? {
        switch self {
        case .default: nil
        case .cacheOnly: "only-if-cached"
        case .networkOnly: "no-cache"
        }
    }
}

/// One emission of ``BasecampClient/observe(requestOptions:_:)`` (SPEC §17
/// "Reactive Reads").
public struct Observed<Value: Sendable>: Sendable {
    /// Where the value came from.
    public enum Source: Sendable, Equatable {
        /// Read from the store without a request.
        case cache
        /// Read over the network (possibly revalidated by a 304).
        case network
    }

    /// The value the read returned.
    public let value: Value
    /// Where it came from.
    public let source: Source
    /// For a network emission: every request of the read was a 304 answered
    /// from the store, so `value` equals the cached emission's and a redraw
    /// can be skipped. Always false for a cache emission.
    public let notModified: Bool

    public init(value: Value, source: Source, notModified: Bool) {
        self.value = value
        self.source = source
        self.notModified = notModified
    }
}

/// Records, for one observe pass, whether every request it sent was a 304
/// answered from the store. Bound through a task-local rather than a
/// request-options value, so callers never see it.
final class CacheRecorder: @unchecked Sendable {
    static let current = TaskLocal<CacheRecorder?>(wrappedValue: nil)

    private let lock = NSLock()
    // Guarded by `lock`.
    private var responses = 0
    private var allNotModified = true

    func record(notModified: Bool) {
        lock.withLock {
            responses += 1
            if !notModified { allNotModified = false }
        }
    }

    var notModified: Bool {
        lock.withLock { responses > 0 && allNotModified }
    }
}

extension BasecampClient {
    /// Reads cached-then-fresh: yields what the store holds, then what the
    /// server says (SPEC §17 "Reactive Reads").
    ///
    /// `read` is any read — a generated operation, a composite — that passes
    /// the options it is handed to every call it makes. A read that drops them
    /// (a composite taking no request options, such as `recordings.summarize`)
    /// sends its cache pass over the network, so don't observe one:
    ///
    /// ```swift
    /// for try await update in client.observe({ options in
    ///     try await account.todos.list(todolistId: 1, requestOptions: options)
    /// }) {
    ///     todos = update.value
    /// }
    /// ```
    ///
    /// With a store, the first pass runs under `.cacheOnly` and emits only if it
    /// succeeds; the second runs under `.default` and always emits (with
    /// `notModified` set when the server answered 304 throughout), or ends the
    /// stream with its error after the cached emission. Without a store there
    /// is one network emission. The options handed to `read` are
    /// `requestOptions` with the policy key replaced. Cancelling the iterating
    /// task, or dropping the stream, cancels the read in flight. Each pass is an
    /// ordinary call, so it fires the hooks any call does and nothing more.
    public func observe<T: Sendable>(
        requestOptions: RequestOptions = .init(),
        _ read: @escaping @Sendable (RequestOptions) async throws -> T
    ) -> AsyncThrowingStream<Observed<T>, any Error> {
        let hasStore = httpClient.hasStore
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    if hasStore {
                        do {
                            let cached = try await read(requestOptions.with(CachePolicy.Key.self, .cacheOnly))
                            continuation.yield(Observed(value: cached, source: .cache, notModified: false))
                        } catch {
                            // A miss, a corrupt entry, anything: no cache
                            // emission. Cancellation is still cancellation.
                            try Task.checkCancellation()
                        }
                    }
                    try Task.checkCancellation()
                    let recorder = CacheRecorder()
                    let fresh = try await CacheRecorder.current.withValue(recorder) {
                        try await read(requestOptions.with(CachePolicy.Key.self, .default))
                    }
                    continuation.yield(Observed(value: fresh, source: .network, notModified: recorder.notModified))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Forgets this client's cached responses: its `cacheIdentity`'s
    /// partition, or the partition its current credential derives. Other
    /// identities' entries are untouched; use the store's own
    /// `clear(partition:)` or `clearAll()` for those.
    public func clearCache() async throws {
        try await httpClient.clearCache()
    }
}

extension AccountClient {
    /// Same as ``BasecampClient/observe(requestOptions:_:)``.
    public func observe<T: Sendable>(
        requestOptions: RequestOptions = .init(),
        _ read: @escaping @Sendable (RequestOptions) async throws -> T
    ) -> AsyncThrowingStream<Observed<T>, any Error> {
        client.observe(requestOptions: requestOptions, read)
    }
}
