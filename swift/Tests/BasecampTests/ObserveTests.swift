import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §13 "Cache Policy and Reactive Reads": observe over an app executor
/// that caches (the cache pass runs) and over the default stack (no SDK store,
/// so one network emission). Adapted from the response-cache branch's observe
/// tests, minus everything that needs the SDK's own store.
final class ObserveTests: XCTestCase {
    private static func project(_ name: String, id: Int = 1) -> Data {
        Data("""
        {"id": \(id), "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "\(name)", \
        "url": "https://3.basecampapi.com/999999999/projects/\(id).json", \
        "app_url": "https://3.basecamp.com/999999999/projects/\(id)", "people": {"team": {"count": 0, "sample": []}}}
        """.utf8)
    }

    /// An executor with its own store: an only-if-cached request is answered
    /// from it or misses; anything else goes to `network` and is stored.
    private final class CachingExecutor: RequestExecutor, @unchecked Sendable {
        private let lock = NSLock()
        private var store: [URL: Data] = [:]
        private var _seen: [ExecutorRequest] = []
        let network: @Sendable (ExecutorRequest) async throws -> Data

        init(network: @escaping @Sendable (ExecutorRequest) async throws -> Data) { self.network = network }

        var seen: [ExecutorRequest] { lock.withLock { _seen } }
        func seed(_ url: URL, _ body: Data) { lock.withLock { store[url] = body } }

        func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
            lock.withLock { _seen.append(request) }
            if request.header("Cache-Control") == "only-if-cached" {
                XCTAssertEqual(request.requestOptions[CachePolicy.Key.self], .cacheOnly)
                guard let body = lock.withLock({ store[request.url] }) else { throw ExecutorError.cacheMiss }
                return ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: body)
            }
            let body = try await network(request)
            lock.withLock { store[request.url] = body }
            return ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: body)
        }
    }

    private static let projectURL = URL(string: "https://3.basecampapi.com/999999999/projects/1.json")!

    private static func collect<T>(_ stream: AsyncThrowingStream<Observed<T>, any Error>) async -> ([Observed<T>], (any Error)?) {
        var emissions: [Observed<T>] = []
        do {
            for try await emission in stream { emissions.append(emission) }
            return (emissions, nil)
        } catch {
            return (emissions, error)
        }
    }

    private func account(_ executor: any RequestExecutor) throws -> AccountClient {
        try makeExecutorClient(executor).forAccount("999999999")
    }

    func testObserveEmitsCacheThenNetworkWhenStored() async throws {
        let executor = CachingExecutor { _ in Self.project("new") }
        executor.seed(Self.projectURL, Self.project("old"))
        let account = try account(executor)

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.value.name), ["old", "new"])
        XCTAssertEqual(emissions.map(\.notModified), [false, false])
        XCTAssertEqual(executor.seen.count, 2, "one execute per pass")
        XCTAssertEqual(executor.seen.last?.requestOptions[CachePolicy.Key.self], .networkOnly)
        XCTAssertEqual(executor.seen.last?.header("Cache-Control"), "no-cache")
    }

    /// Stores only what a networkOnly read brings back; answers cacheOnly from
    /// storage and anything else from the origin without storing it.
    private final class NetworkOnlyStoringExecutor: RequestExecutor, @unchecked Sendable {
        private let lock = NSLock()
        private var store: [URL: Data] = [:]

        func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
            let json = ["Content-Type": "application/json"]
            switch request.requestOptions[CachePolicy.Key.self] {
            case .cacheOnly?:
                guard let body = lock.withLock({ store[request.url] }) else { throw ExecutorError.cacheMiss }
                return ExecutorResponse(status: 200, headers: json, body: body)
            case .networkOnly?:
                let body = ObserveTests.project("origin")
                lock.withLock { store[request.url] = body }
                return ExecutorResponse(status: 200, headers: json, body: body)
            default:
                return ExecutorResponse(status: 200, headers: json, body: ObserveTests.project("origin"))
            }
        }
    }

    func testObservesNetworkPassStoresSoTheNextObserveStartsFromTheCache() async throws {
        let account = try account(NetworkOnlyStoringExecutor())
        let read: @Sendable (RequestOptions) async throws -> Project = { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        }

        let (first, firstError) = await Self.collect(account.observe(read))
        let (second, secondError) = await Self.collect(account.observe(read))

        XCTAssertNil(firstError)
        XCTAssertNil(secondError)
        XCTAssertEqual(first.map(\.source), [.network])
        XCTAssertEqual(second.map(\.source), [.cache, .network])
    }

    func testObserveEmitsOnceWhenNothingStored() async throws {
        let executor = CachingExecutor { _ in Self.project("fresh") }
        let account = try account(executor)

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(emissions.map(\.value.name), ["fresh"])
        XCTAssertEqual(executor.seen.count, 2, "the miss cost an execute, not a network request")
    }

    func testANetworkErrorAfterTheCacheEmissionEndsTheStreamWithIt() async throws {
        let executor = CachingExecutor { _ in throw URLError(.notConnectedToInternet) }
        executor.seed(Self.projectURL, Self.project("old"))
        let account = try account(executor)

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(emissions.map(\.source), [.cache], "the cached emission stands")
        XCTAssertEqual(emissions.first?.value.name, "old")
        XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet, "the executor's own error, as thrown: got \(String(describing: error))")
    }

    func testObserveWithoutAnAppExecutorEmitsOnceFromANetworkOnlyRead() async throws {
        let transport = MockTransport { request in
            (Self.project("fresh"), makeHTTPResponse(url: request.url!.absoluteString))
        }
        let account = makeTestClient(transport: transport).forAccount("999999999")

        let (emissions, _) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(emissions.map(\.source), [.network])
        XCTAssertEqual(transport.requests.count, 1, "no cache-only pass reaches the transport")
        XCTAssertEqual(transport.requests[0].request.value(forHTTPHeaderField: "Cache-Control"), "no-cache")
    }

    func testObservePolicyOverridesTheCallersAndKeepsTheirHeaders() async throws {
        let executor = CachingExecutor { _ in Self.project("p") }
        let account = try account(executor)
        let options = RequestOptions(headers: ["X-Tag": "t"]).with(CachePolicy.Key.self, .networkOnly)

        _ = await Self.collect(account.observe(requestOptions: options) { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertEqual(executor.seen.map { $0.requestOptions[CachePolicy.Key.self] }, [.cacheOnly, .networkOnly])
        XCTAssertEqual(executor.seen.map { $0.header("X-Tag") }, ["t", "t"])
    }

    func testCancellingObserveCancelsTheRequestInFlight() async throws {
        let started = expectation(description: "request started")
        let cancelled = expectation(description: "request cancelled")
        let executor = CachingExecutor { _ in
            started.fulfill()
            do {
                try await Task.sleep(nanoseconds: 30_000_000_000)
            } catch {
                cancelled.fulfill()
                throw error
            }
            return Self.project("late")
        }
        executor.seed(Self.projectURL, Self.project("old"))
        let account = try account(executor)
        let consumer = Task { @Sendable () async -> Int in
            await Self.collect(account.observe { options in
                try await account.projects.get(projectId: 1, requestOptions: options)
            }).0.count
        }
        await fulfillment(of: [started], timeout: 5)
        let begin = Date()
        consumer.cancel()
        await fulfillment(of: [cancelled], timeout: 5)
        let emissionCount = await consumer.value
        XCTAssertLessThan(Date().timeIntervalSince(begin), 5, "the 30 s request was cancelled, not awaited")
        XCTAssertEqual(emissionCount, 1, "only the cached emission")
    }

    // MARK: - An app executor's notModified (SPEC §13 "Revalidated responses")

    /// Answers a cache-only read from "storage" and a network read from the
    /// origin, flagging the network answer for the ids in `revalidated`.
    private func flagging(_ revalidated: Set<Int>) -> TestExecutor {
        TestExecutor { request in
            let json = ["Content-Type": "application/json"]
            let id = Int(request.url.deletingPathExtension().lastPathComponent) ?? 0
            if request.requestOptions[CachePolicy.Key.self] == .cacheOnly {
                return ExecutorResponse(status: 200, headers: json, body: Self.project("same", id: id), notModified: true)
            }
            return ExecutorResponse(
                status: 200, headers: json, body: Self.project("same", id: id), notModified: revalidated.contains(id))
        }
    }

    func testAFlaggedNetworkAnswerUnderAnAppExecutorIsNotModified() async throws {
        let account = try account(flagging([1]))

        let (emissions, error) = await Self.collect(account.observe { options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.notModified), [false, true], "a cache emission is never notModified, flag or not")
    }

    func testOneUnflaggedGetMakesTheNetworkEmissionNotNotModified() async throws {
        let account = try account(flagging([1]))

        let (emissions, error) = await Self.collect(account.observe { options in
            let one = try await account.projects.get(projectId: 1, requestOptions: options)
            let two = try await account.projects.get(projectId: 2, requestOptions: options)
            return [one.name, two.name]
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.notModified), [false, false])
    }

    func testEveryFlaggedGetMakesTheNetworkEmissionNotModified() async throws {
        let account = try account(flagging([1, 2]))

        let (emissions, error) = await Self.collect(account.observe { options in
            let one = try await account.projects.get(projectId: 1, requestOptions: options)
            let two = try await account.projects.get(projectId: 2, requestOptions: options)
            return [one.name, two.name]
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.notModified), [false, true])
    }

    func testAFailedGetTheReadCatchesMakesTheNetworkEmissionNotNotModified() async throws {
        let account = try account(TestExecutor { request in
            let json = ["Content-Type": "application/json"]
            let id = Int(request.url.deletingPathExtension().lastPathComponent) ?? 0
            let cacheOnly = request.requestOptions[CachePolicy.Key.self] == .cacheOnly
            if id == 2 && !cacheOnly { throw URLError(.notConnectedToInternet) }
            return ExecutorResponse(status: 200, headers: json, body: Self.project("same", id: id), notModified: true)
        })

        let (emissions, error) = await Self.collect(account.observe { options in
            let one = try await account.projects.get(projectId: 1, requestOptions: options)
            let two = try? await account.projects.get(projectId: 2, requestOptions: options)
            return [one.name, two?.name ?? "fallback"]
        })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.value), [["same", "same"], ["same", "fallback"]])
        XCTAssertEqual(emissions.map(\.notModified), [false, false], "the fallback is not the cached value")
    }

    func testAReadThatSendsNothingIsNotNotModified() async throws {
        let account = try account(flagging([1]))

        let (emissions, error) = await Self.collect(account.observe { _ in 1 })

        XCTAssertNil(error)
        XCTAssertEqual(emissions.map(\.notModified), [false, false])
    }
}
