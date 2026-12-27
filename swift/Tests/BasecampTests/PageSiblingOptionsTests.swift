import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

private let apiOrigin = "https://3.basecampapi.com"
private let jsonHeaders = ["Content-Type": "application/json"]

private func projectsBody() -> Data {
    Data("""
    [{"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
    "updated_at": "2025-01-01T00:00:00Z", "name": "One", \
    "url": "https://3.basecampapi.com/1/projects/1.json", \
    "app_url": "https://3.basecamp.com/1/projects/1", "people": {"team": {"count": 0, "sample": []}}}]
    """.utf8)
}

private let progressBody = Data(#"{"person": {"id": 1, "name": "x"}, "events": []}"#.utf8)

private func headers(link: String?) -> [String: String] {
    link.map { jsonHeaders.merging(["Link": "<\($0)>; rel=\"next\""]) { a, _ in a } } ?? jsonHeaders
}

/// Counts configure runs across a test's @Sendable closure.
private final class Runs: @unchecked Sendable {
    private let lock = NSLock()
    private var _count = 0
    var count: Int { lock.withLock { _count } }
    func add() { lock.withLock { _count += 1 } }
}

/// SPEC §13 "Per-Call Request Options" and §8 "Single-Page Reads": a page
/// sibling takes request options exactly as its walking method does and
/// threads them to its one request, first page or continuation.
final class PageSiblingOptionsTests: XCTestCase {
    private let cacheOnlyTraced = tracedOptions.with(CachePolicy.Key.self, .cacheOnly)

    func testAPageSiblingsOptionsAndPolicyReachTheExecutor() async throws {
        let next = "\(apiOrigin)/1/projects.json?page=2"
        let executor = TestExecutor { request in
            ExecutorResponse(
                status: 200, headers: headers(link: request.url.query == nil ? next : nil), body: projectsBody())
        }
        let account = try makeExecutorClient(executor).forAccount("1")

        let first = try await account.projects.listPage(requestOptions: cacheOnlyTraced)
        _ = try await account.projects.listPage(continuation: first.next, requestOptions: cacheOnlyTraced)

        XCTAssertEqual(executor.requests.map(\.url.absoluteString), ["\(apiOrigin)/1/projects.json", next])
        XCTAssertTrue(allTraced(executor.requests), "the caller header reaches the first page and the continuation")
        XCTAssertEqual(executor.requests.map { $0.requestOptions[CachePolicy.Key.self] }, [.cacheOnly, .cacheOnly])
        XCTAssertEqual(executor.requests.map { $0.header("Cache-Control") }, ["only-if-cached", "only-if-cached"])
    }

    func testAWrappedPageSiblingsOptionsReachTheExecutor() async throws {
        let executor = TestExecutor { _ in ExecutorResponse(status: 200, headers: jsonHeaders, body: progressBody) }
        let account = try makeExecutorClient(executor).forAccount("1")

        _ = try await account.reports.personProgressPage(personId: 1, requestOptions: cacheOnlyTraced)

        XCTAssertTrue(allTraced(executor.requests))
        XCTAssertEqual(executor.requests.first?.requestOptions[CachePolicy.Key.self], .cacheOnly)
    }

    func testOnTheDefaultStackAPageSiblingsHeaderAndConfigureReachTheRequest() async throws {
        let transport = MockTransport(statusCode: 200, data: projectsBody(), headers: jsonHeaders)
        let account = makeTestClient(transport: transport).forAccount("1")
        let runs = Runs()

        _ = try await account.projects.listPage(requestOptions: RequestOptions(
            headers: ["X-Trace": "trace-1"], configure: { _ in runs.add() }))

        XCTAssertEqual(transport.lastRequest?.request.value(forHTTPHeaderField: "X-Trace"), "trace-1")
        XCTAssertEqual(transport.lastRequest?.requestOptions?.headers["X-Trace"], "trace-1")
        XCTAssertEqual(runs.count, 1)
    }

    func testACacheOnlyPageSiblingWithNothingStoredMissesWithoutARequest() async throws {
        let transport = MockTransport(statusCode: 200, data: projectsBody(), headers: jsonHeaders)
        let account = makeTestClient(transport: transport, enableCache: true).forAccount("1")

        do {
            _ = try await account.projects.listPage(
                requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected cache_miss")
        } catch BasecampError.cacheMiss {}
        XCTAssertEqual(transport.requests.count, 0, "the store answered the policy; nothing was sent")
    }
}

/// SPEC §8 (after "Cross-origin pagination Link headers are rejected") and
/// §13: a walk resolves each next link against the page's final URL, and
/// checks it against the API origin, never the origin an executor reports.
/// Ports Go's TestExecutor_WalksResolveAgainstFinalURLAndCheckTheAPIOrigin.
final class ExecutorWalkOriginTests: XCTestCase {
    private struct WalkCase {
        let name: String
        let body: Data
        let walk: @Sendable (AccountClient) async throws -> Void
    }

    private let walkCases = [
        WalkCase(name: "list", body: projectsBody()) { _ = try await $0.projects.list() },
        WalkCase(name: "wrapped", body: progressBody) { _ = try await $0.reports.personProgress(personId: 1) },
    ]

    /// Answers request n with the n'th page: its final URL and its Link.
    private func pages(_ body: Data, finals: [String], links: [String]) -> TestExecutor {
        let counter = Runs()
        return TestExecutor { request in
            let n = counter.count
            counter.add()
            return ExecutorResponse(
                status: 200, headers: headers(link: n < links.count ? links[n] : nil), body: body,
                url: n < finals.count ? URL(string: finals[n]) : nil)
        }
    }

    /// The error the default stack gives the walk for a next link to target.
    private func defaultStackError(_ wc: WalkCase, target: String) async -> (any Error)? {
        let transport = MockTransport(statusCode: 200, data: wc.body, headers: headers(link: target))
        do {
            try await wc.walk(makeTestClient(transport: transport).forAccount("1"))
            return nil
        } catch {
            return error
        }
    }

    func testARelativeLinkResolvesAgainstEachPagesFinalURL() async throws {
        for wc in walkCases {
            let executor = pages(
                wc.body,
                finals: ["\(apiOrigin)/1/moved/first.json", "\(apiOrigin)/1/elsewhere/second.json"],
                links: ["next.json?page=2", "after.json?page=3"])
            try await wc.walk(makeExecutorClient(executor).forAccount("1"))
            XCTAssertEqual(executor.requests.map(\.url.absoluteString).dropFirst(), [
                "\(apiOrigin)/1/moved/next.json?page=2", "\(apiOrigin)/1/elsewhere/after.json?page=3",
            ], wc.name)
        }
    }

    func testAnAbsoluteLinkBackToTheAPIOriginIsFollowedFromAForeignFinalURL() async throws {
        for wc in walkCases {
            let executor = pages(
                wc.body, finals: ["https://mirror.example.com/1/first.json"],
                links: ["\(apiOrigin)/1/projects.json?page=2"])
            try await wc.walk(makeExecutorClient(executor).forAccount("1"))
            XCTAssertEqual(executor.requests.map(\.url.absoluteString).dropFirst(), [
                "\(apiOrigin)/1/projects.json?page=2",
            ], wc.name)
        }
    }

    func testALinkOnTheFinalURLsForeignOriginIsRefusedAsTheDefaultStackRefusesIt() async throws {
        for wc in walkCases {
            let expected = await defaultStackError(wc, target: "https://mirror.example.com/1/next.json?page=2")
            XCTAssertNotNil(expected, "\(wc.name): the default stack followed a foreign link")
            for link in ["next.json?page=2", "https://mirror.example.com/1/next.json?page=2"] {
                let executor = pages(wc.body, finals: ["https://mirror.example.com/1/first.json"], links: [link])
                do {
                    try await wc.walk(makeExecutorClient(executor).forAccount("1"))
                    XCTFail("\(wc.name): followed \(link)")
                } catch {
                    XCTAssertEqual(
                        String(describing: error), expected.map { String(describing: $0) }, "\(wc.name): \(link)")
                }
                XCTAssertEqual(executor.count, 1, "\(wc.name): \(link)")
            }
        }
    }
}
