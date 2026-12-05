import Foundation

/// How one call uses the response cache (SPEC §13 "Cache Policy and Reactive Reads").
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
    /// Go to the origin before using anything stored (RFC 9111 §5.2.1.4):
    /// validators may be sent and a 304 confirms what is stored; store what
    /// comes back. HTTP's `no-cache`.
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

/// One emission of ``BasecampClient/observe(requestOptions:_:)`` (SPEC §13
/// "Cache Policy and Reactive Reads").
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
    /// from the store, or, under an app executor, came back 2xx with
    /// `ExecutorResponse/notModified` set, so `value` equals the cached
    /// emission's and a redraw can be skipped. False for a read that sent
    /// nothing, and always false for a cache emission.
    public let notModified: Bool

    public init(value: Value, source: Source, notModified: Bool) {
        self.value = value
        self.source = source
        self.notModified = notModified
    }
}

/// One emission of ``BasecampClient/observePages(requestOptions:_:)`` (SPEC
/// §13 "Reactive reads").
public struct ObservedPages<Item: Sendable>: Sendable {
    /// Where the pages came from.
    public typealias Source = Observed<[Page<Item>]>.Source

    /// The pages read, in walk order. A cache emission holds the stored
    /// prefix of the walk; a network emission, the whole walk.
    public let pages: [Page<Item>]
    /// Where they came from.
    public let source: Source
    /// Whether the last page has no `next`: the pages are the whole list.
    /// False for a walk cut short by the client's `maxPages`.
    public let complete: Bool
    /// For a network emission: every page's request was a revalidation, by
    /// `Observed/notModified`'s rule, so the pages equal the stored ones.
    /// Always false for a cache emission.
    public let notModified: Bool

    public init(pages: [Page<Item>], source: Source, complete: Bool, notModified: Bool = false) {
        self.pages = pages
        self.source = source
        self.complete = complete
        self.notModified = notModified
    }
}

/// What one observe network pass saw: every GET's response, and how many of
/// them were a revalidation — a 304 the ETag store answered, or an app
/// executor's 2xx with `ExecutorResponse/notModified` set. `notModified` is
/// true only when every one was (a walk whose every page came back 304).
/// `DefaultExecutor` keeps one per `execute` to set that flag.
final class Revalidation: @unchecked Sendable {
    @TaskLocal static var current: Revalidation?

    private let lock = NSLock()
    private var responses = 0
    private var notModified = 0

    static func record(notModified: Bool) {
        current?.add(notModified: notModified)
    }

    private func add(notModified wasNotModified: Bool) {
        lock.withLock {
            responses += 1
            if wasNotModified { notModified += 1 }
        }
    }

    var allNotModified: Bool {
        lock.withLock { responses > 0 && notModified == responses }
    }
}

/// Whose headers a merge read carries: only the SDK's `Cache-Control`, or
/// the caller's as well. Internal, so no executor or transport can read it.
enum MergeReadHeaders: RequestOptionKey {
    typealias Value = Owner
    enum Owner: Sendable { case sdkOnly, callerSet }
}

extension RequestOptions {
    /// The options for the read a merge-safe composite makes before its write
    /// (SPEC §18 rule 7): the caller's headers, values and `configure`, but the
    /// cache policy is `networkOnly` and `Cache-Control: no-cache` replaces any
    /// caller `Cache-Control`, so every cache beneath it (an app executor's,
    /// a URLCache) revalidates. A merge read served stale writes stale fields
    /// back over a concurrent change.
    /// Validates first (SPEC §13): a refused caller header, `Cache-Control`
    /// included, is a usage error before the read, not stripped into passing.
    package func forMergeRead() throws -> RequestOptions {
        try validate()
        // Captured before Cache-Control is replaced: with no caller header,
        // the read's only header is the SDK's, and the ETag store still
        // revalidates it, stores its answer and evicts on a refusal.
        var options = with(CachePolicy.Key.self, .networkOnly)
            .with(MergeReadHeaders.self, headers.isEmpty ? .sdkOnly : .callerSet)
        for name in options.headers.keys where name.caseInsensitiveCompare("Cache-Control") == .orderedSame {
            options.headers.removeValue(forKey: name)
        }
        options.headers["Cache-Control"] = "no-cache"
        return options
    }
}

extension BasecampClient {
    /// Reads cached-then-fresh: yields what the store holds, then what the
    /// server says (SPEC §13 "Cache Policy and Reactive Reads").
    ///
    /// `read` is any read — a generated operation, a composite — that passes
    /// the options it is handed to every call it makes (every hand-written
    /// composite takes `requestOptions` and passes them on). A read that drops
    /// them sends its cache pass over the network, so don't observe one:
    ///
    /// ```swift
    /// for try await update in client.observe({ options in
    ///     try await account.todos.list(todolistId: 1, requestOptions: options)
    /// }) {
    ///     todos = update.value
    /// }
    /// ```
    ///
    /// With an app executor (SPEC §13 "Request Executor"), the first pass runs
    /// under `.cacheOnly` — one `execute` per request, carrying the policy in
    /// its options and `Cache-Control: only-if-cached` — and emits only if it
    /// succeeds: the executor's `ExecutorError.cacheMiss` or a 504 means
    /// nothing was stored. The second runs under `.networkOnly`, so a cache
    /// beneath it revalidates with the origin and stores the answer, and always emits,
    /// or ends the stream with its error after the cached emission. Under the
    /// default executor with the ETag cache on (`enableCache`), that cache is
    /// the store: the first pass is answered from it without a send, or is a
    /// miss, and a network emission whose every request the origin answered
    /// 304 from that store has `notModified` set. Under an app executor it is
    /// set when every GET `execute` of the pass returned a 2xx with
    /// `ExecutorResponse/notModified` set; one fresh answer, or an executor
    /// that leaves the flag false, makes it false. With neither there is no store, so there is one network
    /// emission: an `only-if-cached` sent to the origin could come back fresh
    /// and be labelled `.cache`. That emission's request still carries
    /// `Cache-Control: no-cache`, as any `.networkOnly` GET does. The options handed to `read` are
    /// `requestOptions` with the policy key replaced. Cancelling the iterating
    /// task, or dropping the stream, cancels the read in flight. Each pass is an
    /// ordinary call, so it fires the hooks any call does and nothing more.
    public func observe<T: Sendable>(
        requestOptions: RequestOptions = .init(),
        _ read: @escaping @Sendable (RequestOptions) async throws -> T
    ) -> AsyncThrowingStream<Observed<T>, any Error> {
        let hasCache = httpClient.appExecutor != nil || httpClient.hasStore
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    if hasCache {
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
                    // The ETag cache answers a 304 with its stored 200; the
                    // log records that, so the emission can say notModified.
                    let log = Revalidation()
                    let fresh = try await Revalidation.$current.withValue(log) {
                        try await read(requestOptions.with(CachePolicy.Key.self, .networkOnly))
                    }
                    continuation.yield(Observed(value: fresh, source: .network, notModified: log.allNotModified))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

extension BasecampClient {
    /// Reads a list cached-then-fresh, a page at a time: yields the walk's
    /// stored prefix, then the whole walk from the server (SPEC §13
    /// "Reactive reads", `observePages`).
    ///
    /// `readPage` is a page sibling (SPEC §8 "Single-Page Reads") called
    /// with a continuation (nil for the first page) and the options to pass on:
    ///
    /// ```swift
    /// for try await update in account.observePages({ continuation, options in
    ///     try await account.todos.listPage(
    ///         todolistId: 1, continuation: continuation, requestOptions: options)
    /// }) {
    ///     todos = update.pages.flatMap(\.items)
    /// }
    /// ```
    ///
    /// The cache pass runs, as ``observe(requestOptions:_:)``'s does, only
    /// with an app executor or the ETag cache: it reads page after page under
    /// `.cacheOnly` and stops at the first miss or error, so a miss on page 2
    /// still yields page 1, with `complete` false. Nothing stored, nothing
    /// yielded. The network pass walks from the first page under
    /// `.networkOnly` and always yields, or ends the stream with its error
    /// after any cache emission. Both passes stop after the client's
    /// `maxPages`, and in both `complete` is whether the last page read had no
    /// `next`: a walk cut short by the cap is not complete. The network
    /// emission's `notModified` is observe's, over every page's request.
    /// Cancelling the iterating task, or dropping the stream, cancels the
    /// read in flight.
    public func observePages<Item: Sendable>(
        requestOptions: RequestOptions = .init(),
        _ readPage: @escaping @Sendable (String?, RequestOptions) async throws -> Page<Item>
    ) -> AsyncThrowingStream<ObservedPages<Item>, any Error> {
        let hasCache = httpClient.appExecutor != nil || httpClient.hasStore
        let maxPages = max(config.maxPages, 1)
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    if hasCache {
                        let cacheOnly = requestOptions.with(CachePolicy.Key.self, .cacheOnly)
                        var hits: [Page<Item>] = []
                        var next: String?
                        repeat {
                            do {
                                hits.append(try await readPage(next, cacheOnly))
                            } catch {
                                // A miss, a corrupt entry, anything: the prefix
                                // so far stands. Cancellation is still cancellation.
                                try Task.checkCancellation()
                                break
                            }
                            next = hits.last?.next
                        } while next != nil && hits.count < maxPages
                        if let last = hits.last {
                            continuation.yield(ObservedPages(pages: hits, source: .cache, complete: last.next == nil))
                        }
                    }
                    try Task.checkCancellation()
                    let networkOnly = requestOptions.with(CachePolicy.Key.self, .networkOnly)
                    var pages: [Page<Item>] = []
                    var next: String?
                    // Every page's request counts, as observe's do.
                    let log = Revalidation()
                    try await Revalidation.$current.withValue(log) {
                        repeat {
                            pages.append(try await readPage(next, networkOnly))
                            next = pages.last?.next
                        } while next != nil && pages.count < maxPages
                    }
                    continuation.yield(ObservedPages(
                        pages: pages, source: .network, complete: pages.last?.next == nil,
                        notModified: log.allNotModified))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

extension AccountClient {
    /// Same as ``BasecampClient/observePages(requestOptions:_:)``.
    public func observePages<Item: Sendable>(
        requestOptions: RequestOptions = .init(),
        _ readPage: @escaping @Sendable (String?, RequestOptions) async throws -> Page<Item>
    ) -> AsyncThrowingStream<ObservedPages<Item>, any Error> {
        client.observePages(requestOptions: requestOptions, readPage)
    }

    /// Same as ``BasecampClient/observe(requestOptions:_:)``.
    public func observe<T: Sendable>(
        requestOptions: RequestOptions = .init(),
        _ read: @escaping @Sendable (RequestOptions) async throws -> T
    ) -> AsyncThrowingStream<Observed<T>, any Error> {
        client.observe(requestOptions: requestOptions, read)
    }
}