import XCTest
@testable import Basecamp
@testable import BasecampExecutorConformance

private final class HitCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var _value = 0
    var value: Int { lock.withLock { _value } }
    func increment() { lock.withLock { _value += 1 } }
}

/// Counts the strategy's runs and sets a fixed bearer.
private final class SpyAuth: AuthStrategy, @unchecked Sendable {
    private let lock = NSLock()
    private var _runs = 0
    let token: String
    init(_ token: String = "real") { self.token = token }
    var runs: Int { lock.withLock { _runs } }
    func authenticate(_ request: inout URLRequest) async throws {
        lock.withLock { _runs += 1 }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }
}

private func op(_ name: String) -> OperationInfo {
    OperationInfo(service: "Test", operation: name, resourceType: "thing", isMutation: false)
}

private func reply(_ request: URLRequest, _ status: Int, _ headers: [String: String] = [:], url: URL? = nil, body: Data = Data("{}".utf8)) -> (Data, URLResponse) {
    (body, HTTPURLResponse(url: url ?? request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!)
}

/// Review round 6 findings on DefaultExecutor and the default stack beneath it.
final class DefaultExecutorHardeningTests: XCTestCase {
    // A1: download hop 1 is origin-checked before the strategy runs.
    func testADownloadOffTheExecutorsOriginIsRefusedBeforeAuth() async throws {
        let auth = SpyAuth()
        let transport = MockTransport { reply($0, 302, ["Location": "https://storage.example.com/x"]) }
        let executor = DefaultExecutor(
            auth: auth, userAgent: "t", config: BasecampConfig(baseURL: "https://other.example.com"), transport: transport)
        let request = ExecutorRequest(
            operation: op("DownloadURL"), method: "GET",
            url: URL(string: "https://3.basecampapi.com/1/blobs/a/download/f.pdf?sig=SECRET")!,
            headers: [:], body: nil, idempotent: true, requestOptions: .init(), kind: .download)

        do {
            _ = try await executor.execute(request)
            XCTFail("expected usage")
        } catch let BasecampError.usage(message, _) {
            XCTAssertFalse(message.contains("SECRET"), message)
        }
        XCTAssertEqual(auth.runs, 0)
        XCTAssertEqual(transport.requests.count, 0)
    }

    // H2: credentials never go over plain HTTP to a non-localhost base URL.
    func testADefaultExecutorOnAPlainHTTPBaseURLRefusesToSend() async throws {
        let auth = SpyAuth()
        let transport = MockTransport { reply($0, 200) }
        let executor = DefaultExecutor(
            auth: auth, userAgent: "t", config: BasecampConfig(baseURL: "http://api.example.com"), transport: transport)
        for kind in [ExecutorRequest.Kind.operation(retryConfig: nil), .page, .download] {
            let request = ExecutorRequest(
                operation: op("GetProject"), method: "GET", url: URL(string: "http://api.example.com/1/projects/1.json")!,
                headers: [:], body: nil, idempotent: true, requestOptions: .init(), kind: kind)
            do {
                _ = try await executor.execute(request)
                XCTFail("expected usage for \(kind)")
            } catch BasecampError.usage {}
        }
        XCTAssertEqual(auth.runs, 0)
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testALocalhostHTTPBaseURLStillSends() async throws {
        let transport = MockTransport { reply($0, 200) }
        let executor = DefaultExecutor(
            accessToken: "t", userAgent: "t", config: BasecampConfig(baseURL: "http://localhost:3000"), transport: transport)
        let response = try await executor.execute(ExecutorRequest(
            operation: op("GetProject"), method: "GET", url: URL(string: "http://localhost:3000/1/projects/1.json")!,
            idempotent: true))
        XCTAssertEqual(response.status, 200)
    }

    // H6: a hand-built request with no policy carries the default stack's own.
    func testAHandBuiltRequestWithNoPolicyCarriesTheOperationsPolicy() {
        let embed = ExecutorRequest(
            operation: op("CreateEmbed"), method: "POST", url: URL(string: "https://3.basecampapi.com/1/x.json")!,
            idempotent: true)
        XCTAssertEqual(embed.retryPolicy.retryOn, [503])
        let download = ExecutorRequest(
            operation: op("DownloadURL"), method: "GET", url: URL(string: "https://3.basecampapi.com/1/x")!,
            idempotent: true)
        XCTAssertEqual(download.retryPolicy.retryOn, HTTPClient.downloadRetryPolicy.retryOn)
        XCTAssertEqual(download.retryPolicy.maxAttempts, HTTPClient.downloadRetryPolicy.maxAttempts)
    }

    func testAHandBuiltDownloadRequestIsSentWithoutFollowingRedirects() async throws {
        let transport = MockTransport { reply($0, 302, ["Location": "https://storage.example.com/x"]) }
        let executor = DefaultExecutor(accessToken: "t", userAgent: "t", transport: transport)
        let response = try await executor.execute(ExecutorRequest(
            operation: op("DownloadURL"), method: "GET", url: URL(string: "https://3.basecampapi.com/1/x")!,
            idempotent: true))
        XCTAssertEqual(response.status, 302)
        XCTAssertEqual(transport.requests.map(\.followsRedirects), [false])
    }

    // H7: the strategy's headers win over the request's, on every attempt.
    func testTheStrategysCredentialWinsOverARequestHeaderOnEveryAttempt() async throws {
        let counter = HitCounter()
        let transport = MockTransport { request in
            counter.increment()
            return reply(request, counter.value == 1 ? 503 : 200)
        }
        let executor = DefaultExecutor(auth: SpyAuth(), userAgent: "t", transport: transport)
        _ = try await executor.execute(ExecutorRequest(
            operation: op("GetProject"), method: "GET", url: URL(string: "https://3.basecampapi.com/1/projects/1.json")!,
            headers: ["Authorization": "Bearer stale"], idempotent: true,
            retryPolicy: RetryConfig(maxAttempts: 2, baseDelayMs: 1, backoff: .constant, retryOn: [503])))
        XCTAssertEqual(
            transport.requests.map { $0.request.value(forHTTPHeaderField: "Authorization") }, ["Bearer real", "Bearer real"])
    }

    // M8: a download hop 1 answered 504 to only-if-cached is a cache miss, sent once.
    func testADownloadsOnlyIfCached504IsACacheMissNotRetried() async throws {
        let transport = MockTransport { reply($0, 504) }
        let client = HTTPClient(
            transport: transport, authStrategy: BearerAuth(tokenProvider: StaticTokenProvider("t")),
            config: BasecampConfig(enableRetry: true).withUserAgent("t"), hooks: NoopHooks(), cache: nil)
        do {
            _ = try await client.perform(ExecutorRequest(
                operation: op("DownloadURL"), method: "GET", url: URL(string: "https://3.basecampapi.com/1/x")!,
                headers: ["Cache-Control": "only-if-cached"], body: nil, idempotent: true,
                requestOptions: .init(), kind: .download))
            XCTFail("expected cache_miss")
        } catch BasecampError.cacheMiss(_, let status) {
            XCTAssertEqual(status, 504)
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    // M9: a wrapped DefaultExecutor's 304 is an app executor's response, so
    // observe does not count it toward notModified.
    func testAWrappedDefaultExecutorsRevalidationDoesNotSetNotModified() async throws {
        let body = Data(#"{"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "name": "P", "url": "https://3.basecampapi.com/1/projects/1.json", "app_url": "https://3.basecamp.com/1/projects/1"}"#.utf8)
        let transport = MockTransport { request in
            request.value(forHTTPHeaderField: "If-None-Match") == "\"v1\""
                ? reply(request, 304, ["ETag": "\"v1\""])
                : reply(request, 200, ["ETag": "\"v1\"", "Content-Type": "application/json"], body: body)
        }
        let executor = DefaultExecutor(
            accessToken: "t", userAgent: "t", config: BasecampConfig(enableCache: true), transport: transport)
        let account = try makeExecutorClient(executor).forAccount("1")
        _ = try await account.projects.get(projectId: 1)

        var emissions: [Observed<Project>] = []
        for try await emission in account.observe({ options in
            try await account.projects.get(projectId: 1, requestOptions: options)
        }) { emissions.append(emission) }

        XCTAssertEqual(emissions.last?.source, .network)
        XCTAssertEqual(emissions.last?.notModified, false)
    }
}

/// A4: a 304 that answered at another URL stores that URL with its Link, so
/// a later cache-only read resolves the continuation the same way.
final class ETagRevalidatedURLTests: XCTestCase {
    func testARevalidationStoresThe304sFinalURL() async throws {
        let a = URL(string: "https://3.basecampapi.com/1/a/projects.json")!
        let b = URL(string: "https://3.basecampapi.com/1/b/projects.json")!
        let counter = HitCounter()
        let transport = MockTransport { request in
            counter.increment()
            return counter.value == 1
                ? reply(request, 200, ["ETag": "\"e\"", "Link": "<next.json?page=2>; rel=\"next\""], url: a, body: Data("[]".utf8))
                : reply(request, 304, ["ETag": "\"e\"", "Link": "<next.json?page=2>; rel=\"next\""], url: b, body: Data())
        }
        let http = makeTestClient(transport: transport, enableCache: true).httpClient
        let url = "https://3.basecampapi.com/1/projects.json"

        _ = try await http.performRequest(method: "GET", url: url, idempotent: true)
        let (_, revalidated) = try await http.performRequest(method: "GET", url: url, idempotent: true)
        let (_, cached) = try await http.performRequest(
            method: "GET", url: url, idempotent: true,
            requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))

        XCTAssertEqual(revalidated.url, b)
        XCTAssertEqual(cached.url, b, "the cache-only read resolves the stored Link against the 304's URL")
        XCTAssertEqual(transport.requests.count, 2)
    }
}

/// A8: non-idempotent-once's client half must see the 503 come back.
final class ExecutorConformanceOnceTests: XCTestCase {
    private struct GetAnswers200: RequestExecutor {
        let inner = DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")
        func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
            if request.method == "GET", request.url.path.hasPrefix("/503/") {
                return ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: Data("[]".utf8))
            }
            return try await inner.execute(request)
        }
    }

    func testAnExecutorWhoseClientGetDoesNotSurfaceThe503FailsNonIdempotentOnce() async {
        let report = await ExecutorConformance.run(GetAnswers200())
        XCTAssertEqual(report["non-idempotent-once"]?.passed, false, report.description)
    }
}
