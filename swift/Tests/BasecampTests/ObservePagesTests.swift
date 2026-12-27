import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

private let apiOrigin = "https://3.basecampapi.com"

private func projects(_ ids: [Int]) -> Data {
    try! JSONSerialization.data(withJSONObject: ids.map { id in
        ["id": id, "name": "Project \(id)", "status": "active",
         "app_url": "https://3.basecamp.com/1/projects/\(id)", "people": ["team": ["count": 0, "sample": [Any]()] as [String: Any]],
         "url": "https://3.basecampapi.com/1/projects/\(id).json",
         "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z"] as [String: Any]
    })
}

/// Two pages of projects. Page 1 always carries an ETag (so the SDK store
/// keeps it); page 2 only when `page2Stored`. `failing` answers 500. With
/// `revalidates`, a request carrying a page's ETag as If-None-Match is
/// answered 304.
private final class TwoPages: @unchecked Sendable {
    private let lock = NSLock()
    private var _requests: [String] = []
    private var _failing = false
    let page2Stored: Bool
    let revalidates: Bool

    init(page2Stored: Bool, revalidates: Bool = false) {
        self.page2Stored = page2Stored
        self.revalidates = revalidates
    }

    var requests: [String] { lock.withLock { _requests } }
    var failing: Bool {
        get { lock.withLock { _failing } }
        set { lock.withLock { _failing = newValue } }
    }

    func handle(_ request: URLRequest) throws -> (Data, URLResponse) {
        let page = (request.url?.query ?? "").contains("page=2") ? 2 : 1
        let failing = lock.withLock { () -> Bool in
            _requests.append("page\(page)")
            return _failing
        }
        if failing {
            return (Data("{}".utf8), HTTPURLResponse(
                url: request.url!, statusCode: 500, httpVersion: "HTTP/1.1", headerFields: [:])!)
        }
        if revalidates, request.value(forHTTPHeaderField: "If-None-Match") == "\"page\(page)\"" {
            return (Data(), HTTPURLResponse(
                url: request.url!, statusCode: 304, httpVersion: "HTTP/1.1", headerFields: ["ETag": "\"page\(page)\""])!)
        }
        var headers = ["Content-Type": "application/json"]
        if page == 1 || page2Stored { headers["ETag"] = "\"page\(page)\"" }
        if page == 1 { headers["Link"] = "<\(apiOrigin)/1/projects.json?page=2>; rel=\"next\"" }
        return (projects(page == 1 ? [1, 2] : [3]), HTTPURLResponse(
            url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
    }
}

/// A flag a test's @Sendable closures share.
private final class ReadFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var _value = false
    var value: Bool { lock.withLock { _value } }
    func set() { lock.withLock { _value = true } }
}

/// SPEC §13 "Reactive reads", observePages: the cached prefix of a walk,
/// then the network walk.
final class ObservePagesTests: XCTestCase {
    private static func collect<T>(
        _ stream: AsyncThrowingStream<ObservedPages<T>, any Error>
    ) async -> ([ObservedPages<T>], (any Error)?) {
        var emissions: [ObservedPages<T>] = []
        do {
            for try await emission in stream { emissions.append(emission) }
            return (emissions, nil)
        } catch {
            return (emissions, error)
        }
    }

    private func observe(_ account: AccountClient) -> AsyncThrowingStream<ObservedPages<Project>, any Error> {
        account.observePages { continuation, options in
            try await account.projects.listPage(continuation: continuation, requestOptions: options)
        }
    }

    func testACachedPrefixThenAMissEmitsThePrefixIncompleteThenTheNetworkWalk() async throws {
        let server = TwoPages(page2Stored: false)
        let account = makeTestClient(transport: MockTransport { try server.handle($0) }, enableCache: true)
            .forAccount("1")
        _ = try await account.projects.listPage()  // stores page 1

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.pages.count), [1, 2])
        XCTAssertEqual(emissions.map(\.complete), [false, true])
        XCTAssertEqual(emissions.last?.pages.flatMap(\.items).map(\.id), [1, 2, 3])
        XCTAssertEqual(server.requests, ["page1", "page1", "page2"], "the cache pass sent nothing")
    }

    func testAWhollyCachedWalkIsACompleteCacheEmission() async throws {
        let server = TwoPages(page2Stored: true)
        let account = makeTestClient(transport: MockTransport { try server.handle($0) }, enableCache: true)
            .forAccount("1")
        _ = try await account.projects.list()  // stores both pages

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.pages.count), [2, 2])
        XCTAssertEqual(emissions.map(\.complete), [true, true])
    }

    func testNothingCachedEmitsTheNetworkWalkAlone() async throws {
        let server = TwoPages(page2Stored: true)
        let account = makeTestClient(transport: MockTransport { try server.handle($0) }, enableCache: true)
            .forAccount("1")

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(server.requests, ["page1", "page2"])
    }

    func testWithNoStoreAndNoExecutorOnlyTheNetworkPassRuns() async throws {
        let server = TwoPages(page2Stored: true)
        let transport = MockTransport { try server.handle($0) }
        let account = makeTestClient(transport: transport).forAccount("1")

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(emissions.map(\.complete), [true])
        XCTAssertEqual(emissions.first?.pages.flatMap(\.items).map(\.id), [1, 2, 3])
        XCTAssertEqual(server.requests, ["page1", "page2"], "no cache pass went to the origin")
        XCTAssertEqual(transport.requests.map { $0.requestOptions?[CachePolicy.Key.self] }, [.networkOnly, .networkOnly])
    }

    private func capped(_ maxPages: Int, _ server: TwoPages) -> AccountClient {
        BasecampClient(
            tokenProvider: StaticTokenProvider("test-token"), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", maxPages: maxPages),
            transport: MockTransport { try server.handle($0) }
        ).forAccount("1")
    }

    /// A network walk stopped by maxPages with a next link left is not
    /// complete, as the cache pass's rule and §8 truncation say: a reader that
    /// reconciles deletions on complete must not drop what it never read.
    func testANetworkWalkCutShortByMaxPagesIsIncomplete() async throws {
        let server = TwoPages(page2Stored: true)

        let (emissions, error) = await Self.collect(observe(capped(1, server)))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(emissions.map(\.complete), [false])
        XCTAssertNotNil(emissions.last?.pages.last?.next)
        XCTAssertEqual(server.requests, ["page1"])
    }

    func testANetworkWalkThatEndsUnderTheCapIsComplete() async throws {
        for cap in [2, 3] {
            let server = TwoPages(page2Stored: true)

            let (emissions, error) = await Self.collect(observe(capped(cap, server)))

            XCTAssertNil(error)
            XCTAssertEqual(emissions.map(\.complete), [true], "cap \(cap)")
            XCTAssertNil(emissions.last?.pages.last?.next)
            XCTAssertEqual(server.requests, ["page1", "page2"])
        }
    }

    func testANetworkErrorAfterTheCacheEmissionEndsTheStreamWithIt() async throws {
        let server = TwoPages(page2Stored: true)
        let account = makeTestClient(transport: MockTransport { try server.handle($0) }, enableCache: true)
            .forAccount("1")
        _ = try await account.projects.list()
        server.failing = true

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertEqual(emissions.map(\.source), [.cache], "the cached emission stands")
        XCTAssertEqual(emissions.first?.pages.count, 2)
        guard case .api? = error as? BasecampError else {
            return XCTFail("expected the 500 as api_error, got \(String(describing: error))")
        }
    }

    /// This executor keeps no page-walk tags, so the cache pass reads page 1
    /// alone (SPEC §13 "Page walks"): nothing proves page 2 is the same read's.
    func testUnderAnAppExecutorTheCachePassIsOneExecutePerPageWithTheCallersOptions() async throws {
        let executor = TestExecutor { request in
            if request.requestOptions[CachePolicy.Key.self] == .cacheOnly {
                guard request.url.query == nil else { throw ExecutorError.cacheMiss }
            }
            let headers = request.url.query == nil
                ? ["Content-Type": "application/json", "Link": "<\(apiOrigin)/1/projects.json?page=2>; rel=\"next\""]
                : ["Content-Type": "application/json"]
            return ExecutorResponse(status: 200, headers: headers, body: projects(request.url.query == nil ? [1, 2] : [3]))
        }
        let account = try makeExecutorClient(executor).forAccount("1")

        let (emissions, error) = await Self.collect(account.observePages(requestOptions: tracedOptions) { continuation, options in
            try await account.projects.listPage(continuation: continuation, requestOptions: options)
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.complete), [false, true])
        XCTAssertEqual(executor.requests.map { $0.requestOptions[CachePolicy.Key.self] },
                       [.cacheOnly, .networkOnly, .networkOnly])
        XCTAssertEqual(executor.requests.map { $0.requestOptions[PageWalk.Key.self]?.page }, [nil, 1, 2],
                       "the network pass's pages carry one walk; the cache pass carries none")
        XCTAssertEqual(Set(executor.requests.compactMap { $0.requestOptions[PageWalk.Key.self]?.id }).count, 1)
        XCTAssertTrue(allTraced(executor.requests))
    }

    func testCancellingTheConsumerCancelsTheReadInFlight() async throws {
        let started = ReadFlag(), cancelled = ReadFlag()
        let executor = TestExecutor { request in
            if request.requestOptions[CachePolicy.Key.self] == .cacheOnly { throw ExecutorError.cacheMiss }
            started.set()
            do {
                try await Task.sleep(nanoseconds: 30_000_000_000)
            } catch {
                cancelled.set()
                throw error
            }
            return ExecutorResponse(status: 200, body: projects([1]))
        }
        let account = try makeExecutorClient(executor).forAccount("1")
        // Built inside the task and returning Sendable Int, as ObserveTests
        // does: an older toolchain refuses to send a stream made out here.
        let consumer = Task { @Sendable () async -> Int in
            await Self.collect(account.observePages { continuation, options in
                try await account.projects.listPage(continuation: continuation, requestOptions: options)
            }).0.count
        }
        for _ in 0..<500 where !started.value { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertTrue(started.value)
        consumer.cancel()
        _ = await consumer.value

        for _ in 0..<500 where !cancelled.value { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertTrue(cancelled.value, "the in-flight read saw the cancellation")
    }

    // MARK: - notModified (SPEC §13 "Reactive reads", observePages)

    func testAWalkTheStoreAnsweredWith304sIsNotModified() async throws {
        let server = TwoPages(page2Stored: true, revalidates: true)
        let account = makeTestClient(transport: MockTransport { try server.handle($0) }, enableCache: true)
            .forAccount("1")

        let (first, firstError) = await Self.collect(observe(account))
        let (second, secondError) = await Self.collect(observe(account))

        XCTAssertNil(firstError)
        XCTAssertNil(secondError)
        XCTAssertEqual(first.map(\.notModified), [false], "two 200s")
        XCTAssertEqual(second.map(\.source), [.cache, .network])
        XCTAssertEqual(second.map(\.notModified), [false, true])
        XCTAssertEqual(second.last?.pages.flatMap(\.items).map(\.id), [1, 2, 3])
    }

    func testOneFreshPageMakesTheWalkNotNotModified() async throws {
        let server = TwoPages(page2Stored: false, revalidates: true)
        let account = makeTestClient(transport: MockTransport { try server.handle($0) }, enableCache: true)
            .forAccount("1")
        _ = try await account.projects.list()  // stores page 1 only

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.notModified), [false, false], "page 1 was a 304, page 2 a fresh 200")
    }

    /// Pages from an app executor: page 1 links to page 2; a network page is
    /// flagged notModified when its number is in `revalidated`. With `tags`,
    /// its cache-only answers carry one walk's tags, so both pages are cached.
    private func flaggingExecutor(_ revalidated: Set<Int>, tags: Bool = true) -> TestExecutor {
        TestExecutor { request in
            let page = request.url.query == nil ? 1 : 2
            let headers = page == 1
                ? ["Content-Type": "application/json", "Link": "<\(apiOrigin)/1/projects.json?page=2>; rel=\"next\""]
                : ["Content-Type": "application/json"]
            let cacheOnly = request.requestOptions[CachePolicy.Key.self] == .cacheOnly
            return ExecutorResponse(
                status: 200, headers: headers, body: projects(page == 1 ? [1, 2] : [3]),
                notModified: cacheOnly || revalidated.contains(page),
                walkTag: cacheOnly && tags ? "w/\(page)" : nil)
        }
    }

    func testUnderAnAppExecutorAWalkWhosePagesAreAllFlaggedIsNotModified() async throws {
        let account = try makeExecutorClient(flaggingExecutor([1, 2])).forAccount("1")

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.notModified), [false, true], "a cache emission is never notModified")
    }

    func testUnderAnAppExecutorOneUnflaggedPageMakesTheWalkNotNotModified() async throws {
        let account = try makeExecutorClient(flaggingExecutor([1])).forAccount("1")

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.notModified), [false, false])
    }

    /// An executor that keeps no tags gets page 1 alone from the cache: a walk
    /// whose every page revalidated still differs from that emission, so it
    /// is not notModified (a caller skipping the redraw would show page 1).
    func testUnderAnAppExecutorWithNoTagsAWalkWhosePagesAreAllFlaggedIsNotModifiedOnlyIfCachedWhole() async throws {
        let account = try makeExecutorClient(flaggingExecutor([1, 2], tags: false)).forAccount("1")

        let (emissions, error) = await Self.collect(observe(account))

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.pages.count), [1, 2])
        XCTAssertEqual(emissions.map(\.notModified), [false, false])
    }

    func testObservedPagesDefaultsNotModifiedToFalse() {
        XCTAssertFalse(ObservedPages<Project>(pages: [], source: .network, complete: true).notModified)
    }
}
