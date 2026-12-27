import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampExecutorConformance

#if canImport(Network)
/// The SDK's ETag cache must see the origin's 304 (SPEC §13 "Revalidated
/// responses").
///
/// A URLCache under the transport keeps the first 200 itself and answers the
/// origin's 304 to the store's `If-None-Match` with that stored 200, so the
/// store never sees a 304 and `observe` never says `notModified`.
/// `URLSession.shared` has one, and was the default transport's session.
final class URLCacheTests: XCTestCase {
    private static let etag = "\"v1\""
    private static let body = """
        {"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "cached", \
        "url": "https://3.basecampapi.com/999999999/projects/1.json", \
        "app_url": "https://3.basecamp.com/999999999/projects/1", "people": {"team": {"count": 0, "sample": []}}}
        """

    /// Answers 304 to its own ETag and 200 otherwise, with the caching headers
    /// Rails sends on an API GET.
    private static func origin() async throws -> LocalHTTPServer {
        try await LocalHTTPServer(respondTo: { request in
            if request["if-none-match"] == etag {
                return .raw("HTTP/1.1 304 Not Modified\r\nETag: \(etag)\r\n"
                    + "Cache-Control: max-age=0, private, must-revalidate\r\nConnection: close\r\n\r\n")
            }
            return .raw("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nETag: \(etag)\r\n"
                + "Cache-Control: max-age=0, private, must-revalidate\r\nContent-Length: \(Data(body.utf8).count)\r\n"
                + "Connection: close\r\n\r\n\(body)")
        })
    }

    /// A session with a URLCache of its own, as an app's might have.
    private static func cachingSession() -> URLSession {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 1 << 20, diskCapacity: 0)
        return URLSession(configuration: configuration)
    }

    private static func status(_ transport: some Transport, _ request: URLRequest) async throws -> Int {
        let (_, response) = try await transport.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode ?? 0
    }

    /// Two reads through `observe` (the first only fills the store); returns
    /// the second's emissions.
    private static func observeTwice(_ client: BasecampClient) async throws -> [Observed<Project>] {
        let account = client.forAccount("999999999")
        _ = try await account.projects.get(projectId: 1)
        var emissions: [Observed<Project>] = []
        for try await emission in account.observe({ options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        }) { emissions.append(emission) }
        return emissions
    }

    private static func config(_ server: LocalHTTPServer) -> BasecampConfig {
        BasecampConfig(baseURL: "http://127.0.0.1:\(server.port)", enableRetry: false, enableCache: true)
    }

    // MARK: - The default transport

    func testTheDefaultTransportHandsBackTheOrigins304() async throws {
        let server = try await Self.origin()
        defer { server.stop() }
        let transport = URLSessionTransport()
        let first = URLRequest(url: URL(string: "http://127.0.0.1:\(server.port)/999999999/projects/1.json")!)
        var second = first
        second.setValue(Self.etag, forHTTPHeaderField: "If-None-Match")

        let firstStatus = try await Self.status(transport, first)
        let secondStatus = try await Self.status(transport, second)
        XCTAssertEqual(firstStatus, 200)
        XCTAssertEqual(secondStatus, 304, "the origin's 304, not a URLCache's stored 200")
        XCTAssertEqual(server.requests.count, 2)
    }

    func testTheDefaultTransportsSessionHasNoURLCache() {
        let configuration = URLSessionTransport.uncachedSession.configuration
        XCTAssertNil(configuration.urlCache)
        XCTAssertEqual(configuration.requestCachePolicy, .reloadIgnoringLocalCacheData)
    }

    func testObserveOverTheDefaultTransportSaysNotModifiedWhenTheOriginAnswers304() async throws {
        let server = try await Self.origin()
        defer { server.stop() }
        let emissions = try await Self.observeTwice(
            BasecampClient(accessToken: "token", userAgent: "urlcache-test", config: Self.config(server)))

        XCTAssertEqual(emissions.map(\.source), [.cache, .network])
        XCTAssertEqual(emissions.map(\.notModified), [false, true], "the network pass was the origin's 304")
        XCTAssertEqual(emissions.last?.value.name, "cached")
        XCTAssertEqual(server.requests.count, 2, "the cache pass sent nothing")
        XCTAssertEqual(server.requests.last?["if-none-match"], Self.etag)
    }

    // MARK: - An app's session with a URLCache

    func testTheStoreSeesThe304OverASessionWithAURLCache() async throws {
        let server = try await Self.origin()
        defer { server.stop() }
        let emissions = try await Self.observeTwice(BasecampClient(
            tokenProvider: StaticTokenProvider("token"), userAgent: "urlcache-test", config: Self.config(server),
            transport: URLSessionTransport(session: Self.cachingSession())))

        XCTAssertEqual(emissions.map(\.notModified), [false, true], "the store's request skipped the session's URLCache")
        XCTAssertEqual(server.requests.last?["if-none-match"], Self.etag)
    }

    func testOnlyARequestTheStoreTakesPartInSkipsTheURLCache() async throws {
        let transport = MockTransport { request in
            let url = request.url!
            let isList = url.path.hasSuffix("/projects.json")
            let secondPage = url.query?.contains("page=2") ?? false
            var headers = ["ETag": Self.etag, "Content-Type": "application/json"]
            if isList, !secondPage { headers["Link"] = "<\(url.absoluteString)?page=2>; rel=\"next\"" }
            let body = isList ? "[\(Self.body)]" : Self.body
            return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!)
        }
        func account(enableCache: Bool) -> AccountClient {
            BasecampClient(
                tokenProvider: StaticTokenProvider("token"), userAgent: "urlcache-test",
                config: BasecampConfig(enableRetry: false, enableCache: enableCache), transport: transport
            ).forAccount("999999999")
        }
        let cached = account(enableCache: true)

        _ = try await cached.projects.get(projectId: 1)
        _ = try await cached.projects.list()
        _ = try await cached.projects.get(
            projectId: 1, requestOptions: .init(headers: ["If-None-Match": "\"caller\""]))
        _ = try await account(enableCache: false).projects.get(projectId: 1)

        let skips = URLRequest.CachePolicy.reloadIgnoringLocalCacheData.rawValue
        let uses = URLRequest.CachePolicy.useProtocolCachePolicy.rawValue
        XCTAssertEqual(transport.requests.map(\.request.cachePolicy.rawValue), [
            skips,  // the store's
            skips,  // a walk's first page
            skips,  // and its next
            uses,   // the caller's own conditional GET
            uses,   // no store: a URLCache may answer, as SPEC §13 "No SDK store" says
        ])
    }

    // MARK: - An app executor over a URLCache (the README's sketch)

    /// Sends over a session with a URLCache and reads the task's metrics to
    /// tell a revalidation from a fresh 200 or a cache-only answer.
    private final class URLCacheExecutor: RequestExecutor, @unchecked Sendable {
        let session = URLCacheTests.cachingSession()
        private let lock = NSLock()
        private var recorded: [(path: String, notModified: Bool)] = []

        func flags(path: String) -> [Bool] { lock.withLock { recorded.filter { $0.path == path }.map(\.notModified) } }

        func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
            var urlRequest = URLRequest(url: request.url)
            urlRequest.httpMethod = request.method
            for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
            if request.header("Cache-Control") == "only-if-cached" {
                urlRequest.cachePolicy = .returnCacheDataDontLoad
            }
            let probe = RevalidationProbe()
            let (data, response) = try await session.data(for: urlRequest, delegate: probe)
            let http = response as! HTTPURLResponse
            if request.header("Cache-Control") == "only-if-cached", data.isEmpty, http.statusCode == 200 {
                throw ExecutorError.cacheMiss
            }
            let result = ExecutorResponse(
                status: http.statusCode, headers: http.allHeaderFields as? [String: String] ?? [:],
                body: data, url: http.url, notModified: http.statusCode == 200 && probe.revalidated)
            lock.withLock { recorded.append((request.url.path, result.notModified)) }
            return result
        }
    }

    func testAURLCacheExecutorThatReadsItsMetricsPassesRevalidationAndFlagsTheSecondProbe() async throws {
        let executor = URLCacheExecutor()
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["revalidation"]?.passed, true, report.description)
        XCTAssertEqual(
            executor.flags(path: "/1/projects/\(ExecutorConformance.probeProjectId).json"), [false, true],
            "URLCache revalidated the second probe, and the metrics said so")
    }

    func testTheMetricsSayNothingForAFresh200OrAnAnswerFromTheCacheAlone() async throws {
        let server = try await Self.origin()
        defer { server.stop() }
        let session = Self.cachingSession()
        let request = URLRequest(url: URL(string: "http://127.0.0.1:\(server.port)/999999999/projects/1.json")!)

        let fresh = RevalidationProbe()
        _ = try await session.data(for: request, delegate: fresh)
        var cacheOnly = request
        cacheOnly.cachePolicy = .returnCacheDataDontLoad
        let local = RevalidationProbe()
        _ = try await session.data(for: cacheOnly, delegate: local)
        let revalidation = RevalidationProbe()
        _ = try await session.data(for: request, delegate: revalidation)

        XCTAssertEqual([fresh.revalidated, local.revalidated, revalidation.revalidated], [false, false, true])
        XCTAssertEqual(server.requests.map { $0["if-none-match"] ?? "none" }, ["none", Self.etag])
    }
}

/// The README's revalidation check: URLCache revalidated the load when the
/// last transaction went to the network and the origin answered it 304.
private final class RevalidationProbe: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var _revalidated = false
    var revalidated: Bool { lock.withLock { _revalidated } }

    func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
        let last = metrics.transactionMetrics.last
        let revalidated = last?.resourceFetchType == .networkLoad
            && (last?.response as? HTTPURLResponse)?.statusCode == 304
        lock.withLock { _revalidated = revalidated }
    }
}
#endif
