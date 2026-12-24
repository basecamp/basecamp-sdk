import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampExecutorConformance

private let apiOrigin = "https://3.basecampapi.com"

private func projects(_ ids: [Int]) -> Data {
    try! JSONSerialization.data(withJSONObject: ids.map { id in
        ["id": id, "name": "Project \(id)", "status": "active",
         "app_url": "https://3.basecamp.com/1/projects/\(id)", "people": ["team": ["count": 0, "sample": [Any]()] as [String: Any]],
         "url": "https://3.basecampapi.com/1/projects/\(id).json",
         "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z"] as [String: Any]
    })
}

/// A list the server rewrites between reads. At version v, page p of
/// `pages` holds project 10v+p (two on page 1: 10v+1 and 10v+9), links to
/// page p+1 below the last, and carries ETag "vVpP" (a request sending it
/// is answered 304). A page in `failing` answers 500, which no store evicts.
private final class ShiftingList: @unchecked Sendable {
    private let lock = NSLock()
    private var _version = 1
    private var _pages = 2
    private var _failing: Set<Int> = []
    private var _requests: [String] = []

    var version: Int {
        get { lock.withLock { _version } }
        set { lock.withLock { _version = newValue } }
    }
    var pages: Int {
        get { lock.withLock { _pages } }
        set { lock.withLock { _pages = newValue } }
    }
    var failing: Set<Int> {
        get { lock.withLock { _failing } }
        set { lock.withLock { _failing = newValue } }
    }
    var requests: [String] { lock.withLock { _requests } }

    static func ids(version: Int, pages: Int) -> [Int] {
        let base: Int = version * 10
        var ids: [Int] = [base + 1, base + 9]
        for page in 1...pages where page > 1 { ids.append(base + page) }
        return ids
    }

    func handle(_ request: URLRequest) -> (Data, HTTPURLResponse) {
        let query = request.url?.query ?? ""
        let page = query.hasPrefix("page=") ? Int(query.dropFirst(5)) ?? 1 : 1
        let (version, pages, failing) = lock.withLock { () -> (Int, Int, Bool) in
            _requests.append("page\(page)")
            return (_version, _pages, _failing.contains(page))
        }
        if failing {
            return (Data("{}".utf8), HTTPURLResponse(
                url: request.url!, statusCode: 500, httpVersion: "HTTP/1.1", headerFields: [:])!)
        }
        let etag = "\"v\(version)p\(page)\""
        if request.value(forHTTPHeaderField: "If-None-Match") == etag {
            return (Data(), HTTPURLResponse(
                url: request.url!, statusCode: 304, httpVersion: "HTTP/1.1", headerFields: ["ETag": etag])!)
        }
        var headers = ["Content-Type": "application/json", "ETag": etag]
        if page < pages { headers["Link"] = "<\(apiOrigin)/1/projects.json?page=\(page + 1)>; rel=\"next\"" }
        let base: Int = version * 10
        let ids: [Int] = page == 1 ? [base + 1, base + 9] : [base + page]
        return (projects(ids), HTTPURLResponse(
            url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
    }
}

/// An app executor with a per-URL store in front of a `ShiftingList`: a
/// networkOnly GET answered 200 is stored, a cacheOnly GET is answered from
/// the store or misses. With `tags`, it stores each request's walk tag and
/// returns it (SPEC §13 "Page walks"); without, it keeps none.
private class StoreExecutor: RequestExecutor, @unchecked Sendable {
    struct Stored {
        let body: Data
        let headers: [String: String]
        let tag: String?
    }

    let server: ShiftingList
    let tags: Bool
    let lock = NSLock()
    var stored: [URL: Stored] = [:]
    private var _cacheOnlyURLs: [URL] = []

    init(_ server: ShiftingList, tags: Bool) {
        self.server = server
        self.tags = tags
    }

    var cacheOnlyURLs: [URL] { lock.withLock { _cacheOnlyURLs } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        if request.requestOptions[CachePolicy.Key.self] == .cacheOnly {
            let entry = lock.withLock { () -> Stored? in
                _cacheOnlyURLs.append(request.url)
                return stored[request.url]
            }
            guard let entry else { throw ExecutorError.cacheMiss }
            return ExecutorResponse(status: 200, headers: entry.headers, body: entry.body, walkTag: tags ? entry.tag : nil)
        }
        let (data, response) = server.handle(URLRequest(url: request.url))
        var headers: [String: String] = [:]
        for (name, value) in response.allHeaderFields { headers["\(name)"] = "\(value)" }
        if response.statusCode == 200 {
            write(request.url, Stored(body: data, headers: headers, tag: request.requestOptions[PageWalk.Key.self]?.tag),
                  walk: request.requestOptions[PageWalk.Key.self])
        }
        return ExecutorResponse(status: response.statusCode, headers: headers, body: data, url: request.url)
    }

    func write(_ url: URL, _ entry: Stored, walk: PageWalk?) {
        lock.withLock { stored[url] = entry }
    }
}

/// A `StoreExecutor` that tags and stages walks: it holds a begun walk's
/// writes until `finishWalk`, and records every begin and finish.
private final class StagingExecutor: StoreExecutor, PageWalkStaging, @unchecked Sendable {
    private var held: [String: [URL: Stored]] = [:]
    private var _calls: [String] = []

    init(_ server: ShiftingList) { super.init(server, tags: true) }

    private var _finishedCancelled = false

    var calls: [String] { lock.withLock { _calls } }
    /// Whether a finishWalk ran in a cancelled task.
    var finishedCancelled: Bool { lock.withLock { _finishedCancelled } }

    func beginWalk(_ id: String) async {
        lock.withLock {
            _calls.append("begin")
            held[id] = [:]
        }
    }

    func finishWalk(_ id: String, commit: Bool) async {
        lock.withLock {
            _calls.append(commit ? "commit" : "abandon")
            _finishedCancelled = _finishedCancelled || Task.isCancelled
            guard let entries = held.removeValue(forKey: id), commit else { return }
            for (url, entry) in entries { stored[url] = entry }
        }
    }

    override func write(_ url: URL, _ entry: Stored, walk: PageWalk?) {
        lock.withLock {
            if let walk, held[walk.id] != nil {
                held[walk.id]?[url] = entry
            } else {
                stored[url] = entry
            }
        }
    }
}

/// Wraps an executor and forwards `execute` alone, as a logging wrapper
/// would: the walks it sees are never begun on what it wraps.
private struct ForwardingExecutor: RequestExecutor {
    let inner: any RequestExecutor
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        try await inner.execute(request)
    }
}

/// SPEC §13 "Page walks": a cache pass never joins pages two reads stored.
final class PageWalkTests: XCTestCase {
    private static func collect(
        _ stream: AsyncThrowingStream<ObservedPages<Project>, any Error>
    ) async -> ([ObservedPages<Project>], (any Error)?) {
        var emissions: [ObservedPages<Project>] = []
        do {
            for try await emission in stream { emissions.append(emission) }
            return (emissions, nil)
        } catch {
            return (emissions, error)
        }
    }

    private func observe(_ account: AccountClient) async -> ([ObservedPages<Project>], (any Error)?) {
        await Self.collect(account.observePages { continuation, options in
            try await account.projects.listPage(continuation: continuation, requestOptions: options)
        })
    }

    private func ids(_ emission: ObservedPages<Project>?) -> [Int] {
        emission?.pages.flatMap(\.items).map(\.id) ?? []
    }

    private func storeClient(_ server: ShiftingList) -> AccountClient {
        makeTestClient(transport: MockTransport { request in server.handle(request) }, enableCache: true)
            .forAccount("1")
    }

    private func executorClient(_ executor: any RequestExecutor, maxPages: Int = 10_000) throws -> AccountClient {
        try BasecampClient(
            executor: executor, userAgent: "test-suite",
            config: BasecampConfig(baseURL: apiOrigin, maxPages: maxPages)
        ).forAccount("1")
    }

    // MARK: - The SDK store keeps the last whole list

    /// The bug: walk B rewrote page 1 and failed on page 2, and the next cache
    /// pass joined B's page 1 to A's page 2 and called it complete.
    func testAWalkThatFailsAfterPageOneLeavesTheLastWholeListCached() async throws {
        let server = ShiftingList()
        let account = storeClient(server)
        _ = await observe(account)  // walk A, version 1
        server.version = 2
        server.failing = [2]

        let (failed, failure) = await observe(account)
        let (next, _) = await observe(account)

        XCTAssertNotNil(failure)
        XCTAssertEqual(ids(failed.first), [11, 19, 12], "the failed walk's cache emission is walk A")
        XCTAssertEqual(next.first?.source, .cache)
        XCTAssertEqual(ids(next.first), [11, 19, 12], "walk A, whole: never B's page 1 joined to A's page 2")
        XCTAssertEqual(next.first?.complete, true)
    }

    func testAFailedListLeavesTheLastWholeListCached() async throws {
        let server = ShiftingList()
        let account = storeClient(server)
        _ = try await account.projects.list()
        server.version = 2
        server.failing = [2]
        do {
            _ = try await account.projects.list()
            XCTFail("page 2 answers 500")
        } catch {}

        let (emissions, _) = await observe(account)

        XCTAssertEqual(ids(emissions.first), [11, 19, 12])
        XCTAssertEqual(emissions.first?.complete, true)
    }

    func testAWalkCommitsTheNewListWhole() async throws {
        let server = ShiftingList()
        let account = storeClient(server)
        _ = await observe(account)
        server.version = 2
        _ = await observe(account)

        let (emissions, error) = await observe(account)

        XCTAssertNil(error)
        XCTAssertEqual(ids(emissions.first), [21, 29, 22])
        XCTAssertEqual(emissions.first?.complete, true)
        XCTAssertEqual(emissions.map(\.notModified), [false, true], "every page a 304 the store answered")
    }

    /// A single-page read of page 1 stores it untagged: the cache pass shows
    /// it alone, never joined to a page 2 another read stored.
    func testASinglePageReadOfPageOneLeavesItAlone() async throws {
        let server = ShiftingList()
        let account = storeClient(server)
        _ = await observe(account)
        server.version = 2
        _ = try await account.projects.listPage()

        let (emissions, _) = await observe(account)

        XCTAssertEqual(ids(emissions.first), [21, 29])
        XCTAssertEqual(emissions.first?.complete, false)
        XCTAssertEqual(emissions.map(\.notModified), [false, false], "the cache emission held fewer pages")
    }

    // MARK: - App executors

    func testAStagingExecutorKeepsTheLastWholeListAndFinishesEveryWalkOnce() async throws {
        let server = ShiftingList()
        let executor = StagingExecutor(server)
        let account = try executorClient(executor)
        _ = await observe(account)
        server.version = 2
        server.failing = [2]
        _ = await observe(account)

        let (emissions, _) = await observe(account)

        XCTAssertEqual(ids(emissions.first), [11, 19, 12])
        XCTAssertEqual(emissions.first?.complete, true)
        XCTAssertEqual(executor.calls, ["begin", "commit", "begin", "abandon", "begin", "abandon"])
    }

    func testATagOnlyExecutorShowsTheNewestReadsPrefixAlone() async throws {
        let server = ShiftingList()
        let account = try executorClient(StoreExecutor(server, tags: true))
        _ = await observe(account)
        server.version = 2
        server.failing = [2]
        _ = await observe(account)

        let (emissions, _) = await observe(account)

        XCTAssertEqual(ids(emissions.first), [21, 29], "B's page 1, never joined to A's page 2")
        XCTAssertEqual(emissions.first?.complete, false)
    }

    func testAnExecutorThatKeepsNoTagsShowsThePageOneAloneAndReadsNoFurther() async throws {
        let server = ShiftingList()
        let executor = StoreExecutor(server, tags: false)
        let account = try executorClient(executor)
        _ = await observe(account)

        let (emissions, _) = await observe(account)

        XCTAssertEqual(ids(emissions.first), [11, 19])
        XCTAssertEqual(emissions.first?.complete, false)
        XCTAssertEqual(executor.cacheOnlyURLs.count, 2, "one cache-only read per pass: page 1")
        XCTAssertEqual(emissions.map(\.notModified), [false, false])
    }

    /// A walk maxPages cut short leaves the old page after it linked: the
    /// tags stop the cache pass there, and the join is never complete.
    func testATruncatedWalkIsNeverJoinedToTheOldPagesAfterIt() async throws {
        let server = ShiftingList()
        server.pages = 3
        let executor = StoreExecutor(server, tags: true)
        _ = await observe(try executorClient(executor, maxPages: 3))
        server.version = 2
        _ = await observe(try executorClient(executor, maxPages: 2))

        let (emissions, _) = await observe(try executorClient(executor, maxPages: 3))

        XCTAssertEqual(ids(emissions.first), [21, 29, 22])
        XCTAssertEqual(emissions.first?.complete, false)
    }

    func testCancellingAWalkAbandonsItOnce() async throws {
        let started = expectation(description: "page 2 in flight")
        let server = ShiftingList()
        let executor = StagingExecutor(server)
        let slow = TestExecutor { request in
            if request.url.query == "page=2", request.requestOptions[CachePolicy.Key.self] != .cacheOnly {
                started.fulfill()
                try await Task.sleep(nanoseconds: 30_000_000_000)
            }
            return try await executor.execute(request)
        }
        let wrapper = StagingWrapper(inner: slow, staging: executor)
        let account = try executorClient(wrapper)
        let consumer = Task { @Sendable () async -> Int in
            await Self.collect(account.observePages { continuation, options in
                try await account.projects.listPage(continuation: continuation, requestOptions: options)
            }).0.count
        }
        await fulfillment(of: [started], timeout: 10)
        consumer.cancel()
        _ = await consumer.value
        // The stream ends for the consumer before the cancelled producer
        // unwinds, so its finishWalk lands a moment later.
        let deadline = Date().addingTimeInterval(10)
        while executor.calls.count < 2, Date() < deadline { try await Task.sleep(nanoseconds: 10_000_000) }
        try await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(executor.calls, ["begin", "abandon"])
        XCTAssertTrue(executor.stored.isEmpty, "page 1 was held, and dropped")
        XCTAssertFalse(executor.finishedCancelled, "a store that stops on cancellation still ends the walk")
    }

    /// A wrapper that forwards execute alone: the default executor beneath
    /// never began the walk, so it stores at once, tagged, and nothing is held
    /// for ever.
    func testAWrappedDefaultExecutorThatIsNotToldOfWalksStoresTaggedPages() async throws {
        let server = ShiftingList()
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: apiOrigin, enableCache: true),
            transport: MockTransport { request in server.handle(request) })
        let account = try executorClient(ForwardingExecutor(inner: inner))
        _ = await observe(account)
        server.version = 2
        _ = await observe(account)

        let (emissions, _) = await observe(account)

        XCTAssertEqual(ids(emissions.first), [21, 29, 22], "walk B, stored at once and whole")
        XCTAssertEqual(emissions.first?.complete, true)
    }

    func testADefaultExecutorToldOfWalksKeepsTheLastWholeList() async throws {
        let server = ShiftingList()
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: apiOrigin, enableCache: true),
            transport: MockTransport { request in server.handle(request) })
        let account = try executorClient(inner)
        _ = await observe(account)
        server.version = 2
        server.failing = [2]
        _ = await observe(account)

        let (emissions, _) = await observe(account)

        XCTAssertEqual(ids(emissions.first), [11, 19, 12])
        XCTAssertEqual(emissions.first?.complete, true)
    }

    // MARK: - The store's rules

    private func entry(_ body: String) -> Data { Data(body.utf8) }

    func testOfTwoOverlappingWalksTheLaterBegunStandsWhicheverCommitsLast() async {
        let cache = ETagCache()
        let a = PageWalk(id: "A", page: 1), b = PageWalk(id: "B", page: 1)
        await cache.beginWalk("A")
        await cache.beginWalk("B")
        cache.store(url: "k", data: entry("a"), etag: "ea", walk: a)
        cache.store(url: "k", data: entry("b"), etag: "eb", walk: b)
        XCTAssertNil(cache.entry(for: "k"), "held, unseen")

        await cache.finishWalk("B", commit: true)
        await cache.finishWalk("A", commit: true)

        XCTAssertEqual(cache.entry(for: "k")?.data, entry("b"))
        XCTAssertEqual(cache.entry(for: "k")?.walkTag, "B/1")
    }

    func testAnAbandonedWalkLeavesTheEntryAsItWas() async {
        let cache = ETagCache()
        cache.store(url: "k", data: entry("old"), etag: "e0")
        await cache.beginWalk("A")
        cache.store(url: "k", data: entry("new"), etag: "e1", walk: PageWalk(id: "A", page: 1))

        await cache.finishWalk("A", commit: false)

        XCTAssertEqual(cache.entry(for: "k")?.data, entry("old"))
        XCTAssertNil(cache.entry(for: "k")?.walkTag)
    }

    func testARemovalDuringAHeldWalkIsNotBroughtBackByItsCommit() async {
        let cache = ETagCache()
        await cache.beginWalk("A")
        cache.store(url: "k", data: entry("a"), etag: "ea", walk: PageWalk(id: "A", page: 1))
        cache.remove("k")

        await cache.finishWalk("A", commit: true)

        XCTAssertNil(cache.entry(for: "k"))
    }

    func testABare304UnderAWalkRetagsTheEntryAndOneOutsideAWalkThatChangesItClearsTheTag() {
        let cache = ETagCache()
        cache.store(url: "k", data: entry("a"), etag: "ea", headers: ["Link": "<p2>"], walk: PageWalk(id: "A", page: 1))
        let snapshot = cache.entry(for: "k")!

        _ = cache.revalidate(url: "k", snapshot: snapshot, etag: "ea", headerNames: ["Link"],
                             walk: PageWalk(id: "B", page: 1), notModifiedValue: { _ in nil })
        XCTAssertEqual(cache.entry(for: "k")?.walkTag, "B/1", "nothing else changed, still retagged")

        let retagged = cache.entry(for: "k")!
        _ = cache.revalidate(url: "k", snapshot: retagged, etag: "ea", headerNames: ["Link"],
                             notModifiedValue: { $0 == "Link" ? "<p3>" : nil })
        XCTAssertNil(cache.entry(for: "k")?.walkTag, "a new Link outside a walk is no walk's page")

        let untagged = cache.entry(for: "k")!
        _ = cache.revalidate(url: "k", snapshot: untagged, etag: "ea", headerNames: ["Link"], notModifiedValue: { _ in nil })
        XCTAssertEqual(cache.entry(for: "k"), untagged, "a bare 304 outside a walk changes nothing")
    }

    func testAWalkNeverBegunHereIsStoredAtOnceTagged() {
        let cache = ETagCache()
        cache.store(url: "k", data: entry("a"), etag: "ea", walk: PageWalk(id: "elsewhere", page: 2))
        XCTAssertEqual(cache.entry(for: "k")?.walkTag, "elsewhere/2")
    }

    func testA304LandingAfterARemovalIsNotHeld() async throws {
        let cache = ETagCache()
        cache.store(url: "k", data: entry("a"), etag: "e")
        let snapshot = try XCTUnwrap(cache.entry(for: "k"))
        await cache.beginWalk("w")
        cache.remove("k")  // another read's 404, while the walk's request was out
        _ = cache.revalidate(
            url: "k", snapshot: snapshot, etag: "e", headerNames: [], walk: PageWalk(id: "w", page: 1),
            notModifiedValue: { _ in nil })
        await cache.finishWalk("w", commit: true)

        XCTAssertNil(cache.entry(for: "k"))
    }

    /// A 304 refreshes only the entry its request carried the validator of.
    /// One that lands after a newer 200 was stored (with or without a 403
    /// removing the page first) is not held, so the walk's commit never
    /// writes the older body back over the newer one.
    func testAWalk304LandingAfterANewerEntryIsNotHeld() async throws {
        for removedFirst in [false, true] {
            let cache = ETagCache()
            cache.store(url: "k", data: entry("old"), etag: "e1")
            let snapshot = try XCTUnwrap(cache.entry(for: "k"))
            await cache.beginWalk("w")
            if removedFirst { cache.remove("k") }  // another read's 403
            cache.store(url: "k", data: entry("new"), etag: "e2")  // another read's 200

            let answered = cache.revalidate(
                url: "k", snapshot: snapshot, etag: "e1", headerNames: [], walk: PageWalk(id: "w", page: 1),
                notModifiedValue: { _ in nil })
            await cache.finishWalk("w", commit: true)

            XCTAssertEqual(answered.data, entry("old"), "the 304 still answers its own request")
            XCTAssertEqual(cache.entry(for: "k")?.data, entry("new"), "removed first: \(removedFirst)")
            XCTAssertEqual(cache.entry(for: "k")?.etag, "e2")
            XCTAssertNil(cache.entry(for: "k")?.walkTag)
        }
    }

    /// An entry stored since under the same ETag is the same body: the walk
    /// still holds the 304's refresh, and its commit retags it.
    func testAWalk304IsHeldOverANewerEntryWithTheSameETag() async throws {
        let cache = ETagCache()
        cache.store(url: "k", data: entry("a"), etag: "e1", headers: ["Link": "<p2>"])
        let snapshot = try XCTUnwrap(cache.entry(for: "k"))
        await cache.beginWalk("w")
        cache.store(url: "k", data: entry("a"), etag: "e1", headers: ["Link": "<p3>"])

        _ = cache.revalidate(
            url: "k", snapshot: snapshot, etag: "e1", headerNames: ["Link"], walk: PageWalk(id: "w", page: 1),
            notModifiedValue: { _ in nil })
        await cache.finishWalk("w", commit: true)

        XCTAssertEqual(cache.entry(for: "k")?.walkTag, "w/1")
    }

    /// Through a client: walk B's page 2 is answered 304 against walk A's
    /// copy after a 403 and a newer 200 of that page landed. The next cache
    /// pass shows B's page 1 alone, never A's old page 2 joined to it as
    /// complete.
    func testAStale304DoesNotBringAnOldPageBackIntoTheNextCachePass() async throws {
        final class Box: @unchecked Sendable { var account: AccountClient?; var phase = 0 }
        let box = Box()
        let server = ShiftingList()
        let transport = MockTransport { request in
            let page2 = request.url?.query == "page=2"
            if page2, box.phase == 1, request.value(forHTTPHeaderField: "If-None-Match") == "\"v1p2\"" {
                // Walk B's conditional GET of page 2 is out. Meanwhile another
                // read is refused, then another stores the page anew.
                box.phase = 2
                _ = try? await box.account?.projects.listPage(options: .init(page: 2))
                box.phase = 3
                _ = try? await box.account?.projects.listPage(options: .init(page: 2))
                box.phase = 4
                // The server answers B's request as of when it arrived: unchanged.
                return (Data(), HTTPURLResponse(
                    url: request.url!, statusCode: 304, httpVersion: "HTTP/1.1", headerFields: ["ETag": "\"v1p2\""])!)
            }
            if page2, box.phase == 2 {
                return (Data("{}".utf8), HTTPURLResponse(
                    url: request.url!, statusCode: 403, httpVersion: "HTTP/1.1", headerFields: [:])!)
            }
            if page2, box.phase == 3 {
                return (projects([42]), HTTPURLResponse(
                    url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "application/json", "ETag": "\"v4p2\""])!)
            }
            return server.handle(request)
        }
        let account = makeTestClient(transport: transport, enableCache: true).forAccount("1")
        box.account = account
        _ = await observe(account)  // walk A stores version 1
        box.phase = 1
        let (walkB, error) = await observe(account)
        XCTAssertNil(error)
        XCTAssertEqual(box.phase, 4, "the interleaving ran")
        XCTAssertEqual(ids(walkB.last), [11, 19, 12], "walk B's network emission is what the server answered")

        server.failing = [1, 2]
        let (next, _) = await observe(account)

        XCTAssertEqual(next.first?.source, .cache)
        XCTAssertEqual(ids(next.first), [11, 19], "B's page 1 alone: page 2 is another read's")
        XCTAssertEqual(next.first?.complete, false)
    }

    func testAWalkThatOutgrowsTheStoreIsForgotten() async {
        let cache = ETagCache(maxEntries: 2)
        cache.store(url: "k1", data: entry("old"), etag: "e")
        await cache.beginWalk("w")
        for page in 1...4 {
            cache.store(url: "k\(page)", data: entry("new"), etag: "n", walk: PageWalk(id: "w", page: page))
        }
        await cache.finishWalk("w", commit: true)

        XCTAssertEqual(cache.data(for: "k1"), entry("old"), "the stored list is left as it was")
        XCTAssertNil(cache.entry(for: "k4"), "no page after the third is stored either")
    }

    func testTheOldestHeldWalkIsForgottenToMakeRoom() async {
        let cache = ETagCache()
        await cache.beginWalk("first")
        cache.store(url: "k", data: entry("a"), etag: "ea", walk: PageWalk(id: "first", page: 1))
        for index in 0..<ETagCache.maxHeldWalks { await cache.beginWalk("w\(index)") }

        // A later page of the forgotten walk is dropped too, not stored at once.
        cache.store(url: "k2", data: entry("b"), etag: "eb", walk: PageWalk(id: "first", page: 2))
        await cache.finishWalk("first", commit: true)

        XCTAssertNil(cache.entry(for: "k"), "forgotten: its commit writes nothing")
        XCTAssertNil(cache.entry(for: "k2"), "nor does a page that lands after")
    }
}

/// An executor that sends through `inner` and stages through `staging`.
private struct StagingWrapper: RequestExecutor, PageWalkStaging {
    let inner: any RequestExecutor
    let staging: any PageWalkStaging
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse { try await inner.execute(request) }
    func beginWalk(_ id: String) async { await staging.beginWalk(id) }
    func finishWalk(_ id: String, commit: Bool) async { await staging.finishWalk(id, commit: commit) }
}

/// An executor over the network with a store, for the conformance suite's
/// page-walk cases, and each way to get them wrong.
private final class WalkStore: RequestExecutor, PageWalkStaging, @unchecked Sendable {
    enum Mode {
        case stages
        /// Correct: stages walks, and returns no tags.
        case stagesUntagged
        /// Wrong: a bare 304 under a walk keeps the entry's old tag.
        case keepsOldTagOn304
        /// Wrong: an overlapping walk's commit writes over a later-begun one's.
        case commitsInFinishOrder
        /// Wrong: stores a begun walk's pages at once.
        case writesThrough
        /// Wrong: a commit brings back an entry a 404 removed.
        case resurrects
        /// Wrong: a 304 stores, or a held walk holds, the entry its request
        /// validated even when a newer one was stored since the request went out.
        case storesLate304s
        /// Correct: sends no validators, so no 304 comes back to it.
        case sendsNoValidators
        /// Wrong (bc3-ios's store): steps aside for any GET carrying
        /// `Fresh-After`, sending no validators and storing nothing.
        case stepsAsideForFreshAfter
        /// Wrong: keeps a response's headers whole, `Freshness` and
        /// `Fresh-After` among them, and answers a 304 with them.
        case keepsFreshnessClaims
        /// Wrong: answers a GET whose options say the default policy from an
        /// entry still fresh by its `max-age`, keying on that option and
        /// ignoring the request's headers, `Fresh-After` and `no-cache`
        /// among them.
        case answersFreshEntries
        /// Wrong: stores correctly, but returns a 200's answer with the
        /// stored (claim-free) headers, dropping `Freshness` and
        /// `Fresh-After` from the response the client reads.
        case stripsAnswerClaims
    }

    /// The response headers a store never keeps (SPEC §13 "Reads that carry
    /// `Fresh-After`"): each describes one exchange.
    static let claimHeaders: Set<String> = ["freshness", "fresh-after"]

    struct Stored {
        let response: ExecutorResponse
        let etag: String?
        let tag: String?
        var stamp = 0
    }

    private let mode: Mode
    private let lock = NSLock()
    private var live: [URL: Stored] = [:]
    private var held: [String: (stamp: Int, entries: [URL: Stored])] = [:]
    private var stamps = 0
    private var revalidations: [String] = []
    private let session: URLSession

    /// - Parameter timeout: the session's request timeout, when not its default.
    init(_ mode: Mode, timeout: TimeInterval? = nil) {
        self.mode = mode
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        if let timeout { configuration.timeoutIntervalForRequest = timeout }
        session = URLSession(configuration: configuration)
    }

    /// How many 304s for a path under `prefix` it answered from the entry
    /// its request validated.
    func revalidated(under prefix: String) -> Int {
        lock.withLock { revalidations.filter { $0.hasPrefix(prefix) }.count }
    }

    func beginWalk(_ id: String) async {
        lock.withLock {
            stamps += 1
            held[id] = (stamps, [:])
        }
    }

    func finishWalk(_ id: String, commit: Bool) async {
        lock.withLock {
            guard let walk = held.removeValue(forKey: id), commit else { return }
            for (url, var entry) in walk.entries {
                if mode != .commitsInFinishOrder, let stamp = live[url]?.stamp, stamp > walk.stamp { continue }
                entry.stamp = walk.stamp
                live[url] = entry
            }
        }
    }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let stored = request.method == "GET" ? lock.withLock { live[request.url] } : nil
        if request.method == "GET", request.requestOptions[CachePolicy.Key.self] == .cacheOnly {
            guard let stored else { throw ExecutorError.cacheMiss }
            return answer(stored.response, tag: mode == .stagesUntagged ? nil : stored.tag)
        }
        let carriesFreshAfter = request.headers.keys.contains { $0.caseInsensitiveCompare("Fresh-After") == .orderedSame }
        if mode == .answersFreshEntries, request.method == "GET",
           (request.requestOptions[CachePolicy.Key.self] ?? .default) == .default, let stored,
           stored.response.headers.contains(where: { $0.key.caseInsensitiveCompare("Cache-Control") == .orderedSame && $0.value.contains("max-age=") }) {
            return answer(stored.response, tag: nil)
        }
        let stepsAside = mode == .stepsAsideForFreshAfter && carriesFreshAfter
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        if mode != .sendsNoValidators, !stepsAside, let etag = stored?.etag {
            urlRequest.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        if let body = request.body { urlRequest.httpBody = try body.readAll() }
        let (data, raw) = try await session.data(for: urlRequest)
        let http = raw as! HTTPURLResponse
        var headers: [String: String] = [:]
        for (name, value) in http.allHeaderFields { headers["\(name)"] = "\(value)" }
        let response = ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
        guard request.method == "GET", !stepsAside else { return response }
        let walk = request.requestOptions[PageWalk.Key.self]
        if http.statusCode == 304, let stored {
            // A bare 304 refreshes the entry it validated, and only while that
            // entry is still the one stored (SPEC §17 step 2): under a walk,
            // retagged with it. Otherwise it answers from the entry it
            // validated, and stores or holds nothing.
            let current = lock.withLock {
                revalidations.append(request.url.path)
                return mode == .storesLate304s || live[request.url]?.etag == stored.etag
            }
            let tag = walk == nil || mode == .keepsOldTagOn304 ? stored.tag : walk?.tag
            if current {
                write(request.url, Stored(response: stored.response, etag: stored.etag, tag: tag, stamp: stored.stamp), walk)
            }
            return answer(stored.response, tag: nil)
        }
        // Every mode honours no-store: read-your-writes' stale answer carries
        // it, and a store that kept it fails that case, not this one.
        let noStore = (http.value(forHTTPHeaderField: "Cache-Control") ?? "").lowercased().contains("no-store")
        if http.statusCode == 200, noStore {
            return response
        }
        if http.statusCode == 200 {
            let kept = mode == .keepsFreshnessClaims ? response : ExecutorResponse(
                status: response.status, headers: headers.filter { !Self.claimHeaders.contains($0.key.lowercased()) },
                body: data, url: http.url)
            write(request.url, Stored(response: kept, etag: http.value(forHTTPHeaderField: "ETag"), tag: walk?.tag), walk)
            if mode == .stripsAnswerClaims { return kept }
        } else if [401, 403, 404, 410].contains(http.statusCode) {
            lock.withLock {
                live[request.url] = nil
                if mode != .resurrects { for id in held.keys { held[id]?.entries[request.url] = nil } }
            }
        }
        return response
    }

    private func write(_ url: URL, _ entry: Stored, _ walk: PageWalk?) {
        lock.withLock {
            if let walk, held[walk.id] != nil, mode != .writesThrough {
                held[walk.id]?.entries[url] = entry
            } else {
                live[url] = entry
            }
        }
    }

    private func answer(_ response: ExecutorResponse, tag: String?) -> ExecutorResponse {
        ExecutorResponse(
            status: response.status, headers: response.headers, body: response.body, url: response.url, walkTag: tag)
    }
}

/// The conformance suite's `page-walk-tag` and `page-walk-staging` cases:
/// what passes, and what each catches.
final class PageWalkConformanceTests: XCTestCase {
    private func check(
        _ executor: any RequestExecutor, _ name: String, fails message: String? = nil, line: UInt = #line
    ) async {
        let other = name == "page-walk-tag" ? "page-walk-staging" : "page-walk-tag"
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report[other]?.passed, true, report.description, line: line)
        if let message {
            XCTAssertEqual(report[name]?.failures.count, 1, report.description, line: line)
            XCTAssertTrue(report[name]?.failures.first?.hasPrefix(message) ?? false, report.description, line: line)
        } else {
            XCTAssertEqual(report[name]?.passed, true, report.description, line: line)
        }
    }

    func testAStoreThatKeepsNoTagsPasses() async {
        let store = WalkStore(.stages)
        await check(TestExecutor { request in
            let response = try await store.execute(request)
            return ExecutorResponse(
                status: response.status, headers: response.headers, body: response.body, url: response.url)
        }, "page-walk-tag")
    }

    func testAStoreThatTagsAloneAndOneThatStagesPass() async {
        let store = WalkStore(.stages)
        await check(TestExecutor { try await store.execute($0) }, "page-walk-tag")
        await check(WalkStore(.stages), "page-walk-staging")
    }

    func testAStoreThatStagesButKeepsNoTagsPasses() async {
        await check(WalkStore(.stagesUntagged), "page-walk-staging")
    }

    func testTheDefaultExecutorWithTheSDKStorePasses() async {
        let executor = DefaultExecutor(
            auth: BearerAuth(tokenProvider: StaticTokenProvider("conformance-token")), userAgent: "conformance",
            config: BasecampConfig(enableCache: true))
        await check(executor, "page-walk-staging")
        // Again on the same executor: the suite's walk ids are fresh per run.
        await check(executor, "page-walk-staging")
    }

    func testAStoreThatKeepsTheOldTagOnA304IsCaught() async {
        await check(WalkStore(.keepsOldTagOn304), "page-walk-tag", fails: "after walk conformance-b revalidated an unchanged entry")
    }

    func testStagingMistakesAreCaught() async {
        await check(WalkStore(.commitsInFinishOrder), "page-walk-staging", fails: "after two overlapping walks committed")
        await check(WalkStore(.resurrects), "page-walk-staging", fails: "a walk that stored an entry before a 404")
        let report = await ExecutorConformance.run(WalkStore(.writesThrough))
        XCTAssertTrue(
            report["page-walk-staging"]?.failures.first?.hasPrefix("while walk conformance-held was begun") ?? false,
            report.description)
    }
}

/// The conformance suite's `late-304` case: what passes, having reached the
/// late 304, and what it catches.
final class Late304ConformanceTests: XCTestCase {
    private static let plain = ExecutorConformance.late304PlainPath
    private static let walk = ExecutorConformance.late304WalkPath
    private static let bothFailures = [
        "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2",
        "a begun walk's page: after the walk committed, the cache-only read answered version 1, not version 2",
    ]

    /// Runs the suite, and returns its report and the paths whose held 304
    /// was released after version 2 was stored.
    private func run(_ executor: any RequestExecutor) async -> (ExecutorConformanceReport, [String]) {
        let state = ServerState()
        let report = await ExecutorConformance.run(executor, state: state)
        return (report, state.late304Reached)
    }

    func testRunsSecondToLastBeforeErrorsPassThrough() {
        XCTAssertEqual(
            ExecutorConformance.caseNames.suffix(5),
            ["page-walk-staging", "read-your-writes", "fresh-after-store", "late-304", "errors-pass-through"])
    }

    func testAStoreThatRefreshesOnlyTheEntryIts304ValidatedPassesOutsideAWalkAndInAStagedOne() async {
        let store = WalkStore(.stages)
        let (report, reached) = await run(store)
        XCTAssertEqual(report["late-304"]?.passed, true, report.description)
        // Both halves reached the late 304: the read outside a walk and the walk's page.
        XCTAssertEqual(reached, [Self.plain, Self.walk])
        XCTAssertEqual(store.revalidated(under: "/late-304/"), 2)
    }

    func testTheSameStoreThatDoesNotStageReachesTheLate304OutsideAWalkAlone() async {
        let store = WalkStore(.stages)
        let (report, reached) = await run(TestExecutor { try await store.execute($0) })
        XCTAssertEqual(report["late-304"]?.passed, true, report.description)
        XCTAssertEqual(reached, [Self.plain])
        XCTAssertEqual(store.revalidated(under: "/late-304/"), 1)
    }

    func testAStoreThatWritesALate304sRefreshOverTheNewerEntryFailsOutsideAWalkAndAfterTheWalkCommits() async {
        let (report, reached) = await run(WalkStore(.storesLate304s))
        // late-304 alone among the cases the correct store passes (its
        // session follows redirects, so it fails write-redirect-not-followed either way).
        let (correct, _) = await run(WalkStore(.stages))
        XCTAssertEqual(
            report.cases.filter { !$0.passed }.map(\.name),
            correct.cases.filter { !$0.passed }.map(\.name) + ["late-304"], report.description)
        XCTAssertEqual(report["late-304"]?.failures, Self.bothFailures, report.description)
        XCTAssertEqual(reached, [Self.plain, Self.walk])
    }

    func testTheSameStoreThatDoesNotStageFailsOutsideAWalkAlone() async {
        let store = WalkStore(.storesLate304s)
        let (report, _) = await run(TestExecutor { try await store.execute($0) })
        XCTAssertEqual(report["late-304"]?.failures, [Self.bothFailures[0]], report.description)
    }

    func testAnExecutorWhoseHeldReadTimesOutBeforeTheReleasePasses() async {
        // A gives up (1 s timeout) while B waits behind it; B then stores
        // version 2 before the release, but no 304 ever reaches A. The store
        // would fail the case had it come back.
        let store = WalkStore(.storesLate304s, timeout: 1)
        let state = ServerState()
        let report = await ExecutorConformance.run(OneAtATime(store), state: state)
        XCTAssertEqual(report["late-304"]?.passed, true, report.description)
        XCTAssertEqual(state.late304Held, [Self.plain], "the server held A")
        XCTAssertEqual(state.late304Reached, [], "A had ended before the release")
        XCTAssertEqual(store.revalidated(under: "/late-304/"), 0)
    }

    func testAStoreThatSendsNoValidatorsPassesNoLate304ComesBack() async {
        let store = WalkStore(.sendsNoValidators)
        let (report, reached) = await run(store)
        XCTAssertEqual(report["late-304"]?.passed, true, report.description)
        XCTAssertEqual(reached, [])
        XCTAssertEqual(store.revalidated(under: "/late-304/"), 0)
    }

    func testTheDefaultExecutorWithoutAStorePassesStoringNothing() async {
        let (report, reached) = await run(DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance"))
        XCTAssertEqual(report["late-304"]?.passed, true, report.description)
        XCTAssertEqual(reached, [])
    }

    /// SPEC §13: a walk is finished exactly once for each `beginWalk`, so a
    /// walk half whose first read throws ends without finishing a walk.
    func testAWalkHalfWhoseFirstReadThrowsFinishesNoWalkItDidNotBegin() async {
        let executor = PairedWalks(.firstReadThrows)
        let (report, reached) = await run(executor)
        XCTAssertEqual(executor.unpaired, [], report.description)
        XCTAssertEqual(reached, [Self.plain])
        XCTAssertEqual(report["late-304"]?.failures.count, 1, report.description)
        XCTAssertTrue(
            report["late-304"]?.failures.first?.hasPrefix("a begun walk's page: the first read threw") ?? false,
            report.description)
    }

    /// Nor does one whose store keeps nothing of the walk page's first read.
    func testAWalkHalfWhoseStoreMissesFinishesNoWalkItDidNotBegin() async {
        let executor = PairedWalks(.storeMisses)
        let (report, reached) = await run(executor)
        XCTAssertEqual(executor.unpaired, [], report.description)
        XCTAssertEqual(reached, [Self.plain])
        XCTAssertEqual(report["late-304"]?.passed, true, report.description)
    }

    /// The SDK's own store (ETagCache, #1285) reaches the late 304 in both
    /// halves, and answers it from the entry it validated without storing it.
    func testTheDefaultExecutorWithTheSDKStorePassesHavingReachedTheLate304() async {
        let executor = NotModifiedCounter(DefaultExecutor(
            auth: BearerAuth(tokenProvider: StaticTokenProvider("conformance-token")), userAgent: "conformance",
            config: BasecampConfig(enableCache: true)))
        let (report, reached) = await run(executor)
        XCTAssertTrue(report.passed, report.description)
        XCTAssertEqual(reached, [Self.plain, Self.walk])
        // Only A is answered 304 on these paths: the store answered each from
        // the entry it validated, and said so.
        XCTAssertEqual(executor.notModified(pathPrefix: "/late-304/"), 2)
    }
}

/// The conformance suite's `fresh-after-store` case: what passes, and what
/// it catches.
final class FreshAfterStoreConformanceTests: XCTestCase {
    private static let prefix = "/fresh-after-store/"
    private static let etag1 = ExecutorConformance.freshAfterStoreETag(1)
    private static let etag2 = ExecutorConformance.freshAfterStoreETag(2)

    private func run(_ executor: any RequestExecutor) async -> (ExecutorConformanceReport, ServerState) {
        let state = ServerState()
        return (await ExecutorConformance.run(executor, state: state), state)
    }

    func testRunsAfterReadYourWritesAndBeforeLate304() {
        let names = ExecutorConformance.caseNames
        XCTAssertEqual(names.firstIndex(of: "fresh-after-store"), names.firstIndex(of: "read-your-writes").map { $0 + 1 })
        XCTAssertEqual(names.firstIndex(of: "late-304"), names.firstIndex(of: "fresh-after-store").map { $0 + 1 })
    }

    func testAStoreThatRevalidatesAndStoresAFreshAfterReadAndKeepsNoClaimPasses() async {
        let store = WalkStore(.stages)
        let (report, state) = await run(store)
        XCTAssertEqual(report["fresh-after-store"]?.passed, true, report.description)
        // Both reads carrying Fresh-After reached the server revalidating
        // the entry then stored; steps 2 and 6 were answered 304.
        XCTAssertEqual(state.freshAfterStoreValidators, [Self.etag1, Self.etag2])
        XCTAssertEqual(store.revalidated(under: Self.prefix), 2)
    }

    func testTheDefaultExecutorWithTheSDKStorePasses() async {
        let executor = NotModifiedCounter(DefaultExecutor(
            auth: BearerAuth(tokenProvider: StaticTokenProvider("conformance-token")), userAgent: "conformance",
            config: BasecampConfig(enableCache: true)))
        let (report, state) = await run(executor)
        XCTAssertEqual(report["fresh-after-store"]?.passed, true, report.description)
        XCTAssertEqual(state.freshAfterStoreValidators, [Self.etag1, Self.etag2], "the store revalidated both reads carrying Fresh-After")
        XCTAssertEqual(executor.notModified(pathPrefix: Self.prefix), 2, "steps 2 and 6 were the store's 304s")
    }

    func testTheDefaultExecutorWithoutAStorePasses() async {
        let (report, state) = await run(DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance"))
        XCTAssertEqual(report["fresh-after-store"]?.passed, true, report.description)
        XCTAssertEqual(state.freshAfterStoreValidators, [nil, nil])
    }

    /// Fails fresh-after-store and nothing a conforming store passes.
    private func failsAlone(_ mode: WalkStore.Mode, line: UInt = #line) async -> [String] {
        let (report, _) = await run(WalkStore(mode))
        let (correct, _) = await run(WalkStore(.stages))
        XCTAssertEqual(
            report.cases.filter { !$0.passed }.map(\.name),
            correct.cases.filter { !$0.passed }.map(\.name) + ["fresh-after-store"], report.description, line: line)
        return report["fresh-after-store"]?.failures ?? []
    }

    func testAStoreThatStepsAsideForAFreshAfterReadIsCaught() async {
        // bc3-ios: no validators, nothing stored, so step 5 answers version 1.
        let failures = await failsAlone(.stepsAsideForFreshAfter)
        XCTAssertTrue(failures.contains { $0.hasPrefix("step 4: a GET carrying Fresh-After reached the server with If-None-Match none") }, "\(failures)")
        XCTAssertTrue(failures.contains { $0.hasPrefix("step 5: the cache-only read answered version 1") }, "\(failures)")
    }

    func testAStoreThatStripsTheClaimsFromItsAnswerIsCaught() async {
        let failures = await failsAlone(.stripsAnswerClaims)
        XCTAssertEqual(failures, [
            "step 4: the answer to a GET carrying Fresh-After carried no claims, not the server's Freshness: fresh, Fresh-After: \(ExecutorConformance.freshAfterStoreToken): the executor returned the stored copy's headers, not the response's",
        ])
    }

    func testAStoreThatKeepsTheClaimsIsCaught() async {
        let failures = await failsAlone(.keepsFreshnessClaims)
        XCTAssertEqual(failures, [
            "step 5: the cache-only answer carried Freshness: fresh, Fresh-After: \(ExecutorConformance.freshAfterStoreToken): a store keeps neither Freshness nor Fresh-After",
            "step 6: the answer to a bare 304 carried Freshness: fresh, Fresh-After: \(ExecutorConformance.freshAfterStoreToken): a stored claim was carried into it",
        ])
    }

    func testAStoreThatAnswersAFreshAfterReadFromAFreshEntryIsCaught() async {
        let failures = await failsAlone(.answersFreshEntries)
        XCTAssertTrue(failures.contains { $0.hasPrefix("step 4: a GET carrying Fresh-After came back HTTP 200 with version 1 without reaching the server") }, "\(failures)")
    }
}

/// A `WalkStore` that stages walks and records each finish of a walk not
/// begun, or finished already. Late-304's walk page goes wrong as `page` says;
/// its plain page doesn't, so the walk half runs.
private final class PairedWalks: RequestExecutor, PageWalkStaging, @unchecked Sendable {
    enum WalkPage {
        /// Every read of the walk page but a cache-only one throws.
        case firstReadThrows
        /// A cache-only read of the walk page misses, as from a store that keeps nothing.
        case storeMisses
    }

    private struct Refused: Error {}

    private let store = WalkStore(.stages)
    private let page: WalkPage
    private let lock = NSLock()
    private var begun: Set<String> = []
    private var _unpaired: [String] = []

    init(_ page: WalkPage) { self.page = page }

    /// The ids finished with no `beginWalk` before, or finished twice.
    var unpaired: [String] { lock.withLock { _unpaired } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        if request.url.path == ExecutorConformance.late304WalkPath {
            let cacheOnly = request.requestOptions[CachePolicy.Key.self] == .cacheOnly
            switch page {
            case .firstReadThrows where !cacheOnly: throw Refused()
            case .storeMisses where cacheOnly: throw ExecutorError.cacheMiss
            default: break
            }
        }
        return try await store.execute(request)
    }

    func beginWalk(_ id: String) async {
        lock.withLock { _ = begun.insert(id) }
        await store.beginWalk(id)
    }

    func finishWalk(_ id: String, commit: Bool) async {
        lock.withLock { if begun.remove(id) == nil { _unpaired.append(id) } }
        await store.finishWalk(id, commit: commit)
    }
}

/// Sends through `inner` one request at a time, as an executor with one
/// connection does. Stages nothing.
private struct OneAtATime: RequestExecutor {
    let inner: any RequestExecutor
    private let turnstile = Turnstile()
    init(_ inner: any RequestExecutor) { self.inner = inner }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        await turnstile.enter()
        do {
            let response = try await inner.execute(request)
            await turnstile.leave()
            return response
        } catch {
            await turnstile.leave()
            throw error
        }
    }
}

/// Lets one caller through at a time, the rest in arrival order.
private actor Turnstile {
    private var busy = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func enter() async {
        guard busy else { busy = true; return }
        await withCheckedContinuation { waiting.append($0) }
    }

    func leave() {
        if waiting.isEmpty { busy = false } else { waiting.removeFirst().resume() }
    }
}

/// Forwards to a default executor, staging included, and counts the
/// responses it flagged `notModified`, by path.
private final class NotModifiedCounter: RequestExecutor, PageWalkStaging, @unchecked Sendable {
    let inner: DefaultExecutor
    private let lock = NSLock()
    private var paths: [String] = []
    init(_ inner: DefaultExecutor) { self.inner = inner }

    func notModified(pathPrefix: String) -> Int { lock.withLock { paths.filter { $0.hasPrefix(pathPrefix) }.count } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        if response.notModified { lock.withLock { paths.append(request.url.path) } }
        return response
    }

    func beginWalk(_ id: String) async { await inner.beginWalk(id) }
    func finishWalk(_ id: String, commit: Bool) async { await inner.finishWalk(id, commit: commit) }
}
