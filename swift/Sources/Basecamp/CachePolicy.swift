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

/// One page of a page walk (SPEC §13 "Page walks"): the request option the
/// SDK sets on every page request of an `observePages` network pass and of a
/// paginated `list` that reads every page. A store keeps ``tag`` with the
/// entry the request stores (a 200, or a 304 that refreshes it), and returns
/// it in `ExecutorResponse/walkTag` when it answers a cache-only read, so the
/// next cache pass never joins pages two reads stored.
public struct PageWalk: Sendable, Hashable {
    /// The walk's id: fresh per walk, never containing "/".
    public let id: String
    /// 1 for the first page, k for the k-th.
    public let page: Int

    public init(id: String, page: Int) {
        self.id = id
        self.page = page
    }

    /// What a store keeps with the entry: `id/page`.
    public var tag: String { "\(id)/\(page)" }

    /// The request-options key the SDK sets the walk under.
    public enum Key: RequestOptionKey {
        public typealias Value = PageWalk
    }
}

/// A store that holds a page walk's writes until the walk ends (SPEC §13
/// "Page walks"), so a failed or cancelled walk leaves the last finished one
/// whole. Optional: an app executor that conforms is called with
/// ``beginWalk(_:)`` before a walk's first request and ``finishWalk(_:commit:)``
/// exactly once after its last, cancellation included. It holds only the ids
/// begun on it: a request carrying a walk it never began (an executor wrapped
/// by one that does not forward these calls) is stored at once, tagged.
///
/// `finishWalk(id, commit: true)` writes the held entries, each over the
/// entry stored now unless that entry was written by a walk begun later;
/// `commit: false` drops them. A removal (401, 403, 404, 410) is never held:
/// it applies at once and drops that URL from every held walk. Held writes
/// stay in memory and are bounded. `DefaultExecutor` conforms, for its store.
public protocol PageWalkStaging: Sendable {
    /// A walk with this id is about to send its first request.
    func beginWalk(_ id: String) async
    /// The walk ended: write what it held (`commit`), or drop it.
    func finishWalk(_ id: String, commit: Bool) async
}

/// The walk tags of the cache-only answers one read got (SPEC §13 "Page
/// walks"). The read's tag is the one answer's, and none when it got none,
/// several, or one with no tag. `observePages` keeps one per cache-pass page.
final class WalkTags: @unchecked Sendable {
    @TaskLocal static var current: WalkTags?

    private let lock = NSLock()
    private var answers = 0
    private var last: String?

    static func record(_ tag: String?) {
        current?.add(tag)
    }

    private func add(_ tag: String?) {
        lock.withLock {
            answers += 1
            last = tag.flatMap { $0.isEmpty ? nil : $0 }
        }
    }

    var tag: String? {
        lock.withLock { answers == 1 ? last : nil }
    }

    /// Reads under a log of its own and returns the read's tag beside it.
    static func reading<T>(_ read: () async throws -> T) async throws -> (T, String?) {
        let log = WalkTags()
        let value = try await $current.withValue(log) { try await read() }
        return (value, log.tag)
    }
}

extension RequestOptions {
    /// These options for page `page` of walk `walkId`, or with no walk at
    /// all when `walkId` is nil.
    func forWalkPage(_ walkId: String?, _ page: Int) -> RequestOptions {
        var options = self
        options[PageWalk.Key.self] = walkId.map { PageWalk(id: $0, page: page) }
        return options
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

/// Whose headers an `edit` composite's read carries: only the SDK's
/// `Cache-Control`, or the caller's as well. Internal, so no executor or transport can read it.
enum MergeReadHeaders: RequestOptionKey {
    typealias Value = Owner
    enum Owner: Sendable { case sdkOnly, callerSet }
}

extension RequestOptions {
    /// The options for the read an `edit` composite makes before its write
    /// (SPEC §18 rule 7): the caller's headers, values and `configure`, but the
    /// cache policy is `networkOnly` and `Cache-Control: no-cache` replaces any
    /// caller `Cache-Control`, so every cache beneath it (an app executor's,
    /// a URLCache) revalidates. A read served stale hands the edit's closure
    /// stale values to build its write from.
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
    /// still yields page 1, with `complete` false. It never joins pages two
    /// reads stored (SPEC §13 "Page walks"): a later page counts only if the
    /// walk that stored page 1 stored it, by the tag the store returns
    /// (`ExecutorResponse/walkTag`), and a page 1 with no tag is yielded
    /// alone. Nothing stored, nothing yielded. The network pass is a page
    /// walk: it walks from the first page under `.networkOnly`, each page
    /// carrying its ``PageWalk``, and a store that stages walks (the ETag
    /// cache, an executor conforming to ``PageWalkStaging``) writes the pages
    /// only once the walk ends, so a failed walk leaves the last whole list
    /// cached. It always yields, or ends the stream with its error after any
    /// cache emission. Both passes stop after the client's `maxPages`, and in
    /// both `complete` is whether the last page read had no `next`: a walk
    /// cut short by the cap is not complete. The network emission's
    /// `notModified` is observe's, over every page's request, and needs the
    /// cache emission to have held as many pages. Cancelling the iterating
    /// task, or dropping the stream, cancels the read in flight.
    public func observePages<Item: Sendable>(
        requestOptions: RequestOptions = .init(),
        _ readPage: @escaping @Sendable (String?, RequestOptions) async throws -> Page<Item>
    ) -> AsyncThrowingStream<ObservedPages<Item>, any Error> {
        let hasCache = httpClient.appExecutor != nil || httpClient.hasStore
        let maxPages = max(config.maxPages, 1)
        let httpClient = httpClient
        // A walk is the SDK's to set: none rides in from the caller.
        let requestOptions = requestOptions.forWalkPage(nil, 1)
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var cachedPages = 0
                    if hasCache {
                        let cacheOnly = requestOptions.with(CachePolicy.Key.self, .cacheOnly)
                        var hits: [Page<Item>] = []
                        // The walk that stored the first page: later pages count
                        // only if the same walk stored them, as its next pages
                        // (SPEC §13 "Page walks"). A first page with no tag
                        // proves nothing about the second, so it stands alone.
                        var walkId: String?
                        var next: String?
                        repeat {
                            let page: Page<Item>
                            let tag: String?
                            do {
                                (page, tag) = try await WalkTags.reading { try await readPage(next, cacheOnly) }
                            } catch {
                                // A miss, a corrupt entry, anything: the prefix
                                // so far stands. Cancellation is still cancellation.
                                try Task.checkCancellation()
                                break
                            }
                            if hits.isEmpty {
                                walkId = tag.flatMap { $0.hasSuffix("/1") ? String($0.dropLast(2)) : nil }
                            } else if walkId.map({ tag != PageWalk(id: $0, page: hits.count + 1).tag }) ?? true {
                                break
                            }
                            hits.append(page)
                            next = page.next
                        } while next != nil && walkId != nil && hits.count < maxPages
                        if let last = hits.last {
                            cachedPages = hits.count
                            continuation.yield(ObservedPages(pages: hits, source: .cache, complete: last.next == nil))
                        }
                    }
                    try Task.checkCancellation()
                    let networkOnly = requestOptions.with(CachePolicy.Key.self, .networkOnly)
                    // Every page's request counts, as observe's do.
                    let log = Revalidation()
                    let pages: [Page<Item>] = try await httpClient.runPageWalk { walkId in
                        var pages: [Page<Item>] = []
                        var next: String?
                        try await Revalidation.$current.withValue(log) {
                            repeat {
                                pages.append(try await readPage(next, networkOnly.forWalkPage(walkId, pages.count + 1)))
                                next = pages.last?.next
                            } while next != nil && pages.count < maxPages
                        }
                        return pages
                    }
                    // notModified says the pages equal the cached emission's,
                    // so it needs that emission to have held all of them.
                    continuation.yield(ObservedPages(
                        pages: pages, source: .network, complete: pages.last?.next == nil,
                        notModified: log.allNotModified && cachedPages == pages.count))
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