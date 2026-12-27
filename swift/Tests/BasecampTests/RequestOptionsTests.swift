import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §13 "Per-Call Request Options": the options reach the transport on
/// every request a call makes, caller headers are validated once up front, and
/// the empty default changes nothing.
final class RequestOptionsTests: XCTestCase {

    private enum CachePolicyKey: RequestOptionKey {
        typealias Value = String
    }

    private enum TraceKey: RequestOptionKey {
        typealias Value = Int
    }

    private static let projectJSON = """
    {"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
    "updated_at": "2025-01-01T00:00:00Z", "name": "P", \
    "url": "https://3.basecampapi.com/999999999/projects/1.json", \
    "app_url": "https://3.basecamp.com/999999999/projects/1", "people": {"team": {"count": 0, "sample": []}}}
    """

    private static let projectData = Data(projectJSON.utf8)
    private static let projectListData = Data("[\(projectJSON)]".utf8)

    private static let options = RequestOptions(headers: ["X-Request-Tag": "tag"])
        .with(CachePolicyKey.self, "cache-only")

    // MARK: - The value type

    func testTypedValuesRoundTrip() {
        var options = RequestOptions().with(CachePolicyKey.self, "network")
        options[TraceKey.self] = 42
        XCTAssertEqual(options[CachePolicyKey.self], "network")
        XCTAssertEqual(options.value(for: TraceKey.self), 42)
        XCTAssertFalse(options.isEmpty)
        XCTAssertTrue(RequestOptions().isEmpty)
        XCTAssertNil(RequestOptions()[CachePolicyKey.self])
    }

    // MARK: - Propagation

    func testOptionsAndCallerHeaderReachEveryRetryAttempt() async throws {
        let transport = MockTransport { request in
            let count = transportCount(request)
            return count == 1
                ? (Data(), makeHTTPResponse(statusCode: 503, headers: ["Retry-After": "0"]))
                : (Self.projectData, makeHTTPResponse())
        }
        CallCounter.reset()
        let account = makeTestAccountClient(transport: transport, enableRetry: true)

        _ = try await account.projects.get(projectId: 1, requestOptions: Self.options)

        XCTAssertEqual(transport.requests.count, 2)
        for recorded in transport.requests {
            XCTAssertEqual(recorded.request.value(forHTTPHeaderField: "X-Request-Tag"), "tag")
            XCTAssertEqual(recorded.requestOptions?[CachePolicyKey.self], "cache-only")
        }
    }

    func testOptionsReachNetworkErrorRetry() async throws {
        CallCounter.reset()
        let transport = MockTransport { request in
            if transportCount(request) == 1 { throw URLError(.networkConnectionLost) }
            return (Self.projectData, makeHTTPResponse())
        }
        let account = makeTestAccountClient(transport: transport, enableRetry: true)
        let configured = Self.options

        let _: Project = try await account.projects.request(
            OperationInfo(service: "Projects", operation: "GetProject", resourceType: "project", isMutation: false),
            method: "GET", path: "/projects/1.json",
            retryConfig: RetryConfig(maxAttempts: 2, baseDelayMs: 1, backoff: .constant, retryOn: [503]),
            requestOptions: configured)

        XCTAssertEqual(transport.requests.count, 2)
        for recorded in transport.requests {
            XCTAssertEqual(recorded.request.value(forHTTPHeaderField: "X-Request-Tag"), "tag")
            XCTAssertEqual(recorded.requestOptions?[CachePolicyKey.self], "cache-only")
        }
    }

    func testOptionsReachEveryPageOfAWalk() async throws {
        let transport = MockTransport { request in
            if request.url?.query?.contains("page=2") == true {
                return (Self.projectListData, makeHTTPResponse())
            }
            return (Self.projectListData, makeHTTPResponse(headers: [
                "Link": "<https://3.basecampapi.com/999999999/projects.json?page=2>; rel=\"next\"",
            ]))
        }
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.projects.list(requestOptions: Self.options)

        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(transport.requests.count, 2)
        for recorded in transport.requests {
            XCTAssertTrue(recorded.followsRedirects)
            XCTAssertEqual(recorded.request.value(forHTTPHeaderField: "X-Request-Tag"), "tag")
            XCTAssertEqual(recorded.requestOptions?[CachePolicyKey.self], "cache-only")
        }
    }

    func testConfigureRunsOnEveryAttemptAfterTheSDKsHeaders() async throws {
        CallCounter.reset()
        let transport = MockTransport { request in
            transportCount(request) == 1
                ? (Data(), makeHTTPResponse(statusCode: 503, headers: ["Retry-After": "0"]))
                : (Data(), makeHTTPResponse(statusCode: 204))
        }
        let account = makeTestAccountClient(transport: transport, enableRetry: true)
        let seen = SeenAuthorization()
        let options = RequestOptions(headers: ["X-Request-Tag": "tag"]) { request in
            // configure sees the SDK's last word: auth, UA and caller headers.
            seen.append(request.value(forHTTPHeaderField: "Authorization"))
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Request-Tag"), "tag")
            // It is code the caller wrote, so it may change anything but the
            // origin, and
            // starts from the SDK's copy each attempt (no accumulation).
            let previous = request.value(forHTTPHeaderField: "X-Attempt") ?? ""
            request.setValue(previous + "x", forHTTPHeaderField: "X-Attempt")
            request.setValue("caller-ua", forHTTPHeaderField: "User-Agent")
        }

        try await account.projects.trash(projectId: 1, requestOptions: options)

        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(seen.values, ["Bearer test-token", "Bearer test-token"])
        for recorded in transport.requests {
            XCTAssertEqual(recorded.request.value(forHTTPHeaderField: "X-Attempt"), "x")
            XCTAssertEqual(recorded.request.value(forHTTPHeaderField: "User-Agent"), "caller-ua")
        }
    }

    func testMutationKeepsContentTypeAndCarriesOptions() async throws {
        let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse(statusCode: 201)) }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.create(
            req: CreateProjectRequest(name: "New"),
            requestOptions: RequestOptions(headers: ["Idempotency-Key": "k"]))

        let request = try XCTUnwrap(transport.lastRequest?.request)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Idempotency-Key"), "k")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    func testOptionsDoNotPersistPastTheCall() async throws {
        let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.get(projectId: 1, requestOptions: Self.options)
        _ = try await account.projects.get(projectId: 1)

        let second = try XCTUnwrap(transport.lastRequest)
        XCTAssertNil(second.request.value(forHTTPHeaderField: "X-Request-Tag"))
        XCTAssertEqual(second.requestOptions?.isEmpty, true)
    }

    // MARK: - Empty default and the wire

    func testEmptyOptionsChangeNothing() async throws {
        let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.get(projectId: 1)
        _ = try await account.projects.get(projectId: 1, requestOptions: RequestOptions())

        let requests = transport.requests.map(\.request)
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0], requests[1])
        XCTAssertEqual(
            Set((requests[0].allHTTPHeaderFields ?? [:]).keys.map { $0.lowercased() }),
            ["authorization", "user-agent", "accept"])
    }

    func testValuesNeverReachTheWire() async throws {
        let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
        let account = makeTestAccountClient(transport: transport)
        let marker = "opaque-marker-value-7f3a"

        _ = try await account.projects.get(
            projectId: 1, requestOptions: RequestOptions().with(CachePolicyKey.self, marker))

        let request = try XCTUnwrap(transport.lastRequest?.request)
        let wire = (request.allHTTPHeaderFields ?? [:]).map { "\($0.key): \($0.value)" }.joined(separator: "\n")
            + (request.url?.absoluteString ?? "")
            + String(decoding: request.httpBody ?? Data(), as: UTF8.self)
        XCTAssertFalse(wire.contains(marker))
        XCTAssertEqual(transport.lastRequest?.requestOptions?[CachePolicyKey.self], marker)
    }

    // MARK: - Refusals: zero requests

    func testOwnedHeadersRefusedCaseInsensitivelyBeforeAnyRequest() async {
        for name in ["Authorization", "authorization", "USER-AGENT", "Accept", "content-type"] {
            let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
            let account = makeTestAccountClient(transport: transport)
            await assertUsage(name) {
                _ = try await account.projects.get(
                    projectId: 1, requestOptions: RequestOptions(headers: [name: "x"]))
            }
            XCTAssertEqual(transport.requests.count, 0, name)
        }
    }

    func testTransportHeadersRefusedBeforeAnyRequest() async {
        for name in ["Host", "content-length", "Transfer-Encoding", "connection", "Keep-Alive", "upgrade", "Expect", "te", "Trailer"] {
            let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
            let account = makeTestAccountClient(transport: transport)
            await assertUsage(name) {
                _ = try await account.projects.get(
                    projectId: 1, requestOptions: RequestOptions(headers: [name: "x"]))
            }
            XCTAssertEqual(transport.requests.count, 0, name)
        }
    }

    func testUnsafeHeadersRefusedBeforeAnyRequest() async {
        let cases: [(String, String)] = [
            ("X-Tag", "a\r\nX-Injected: 1"),
            ("X-Tag", "a\nb"),
            ("X-Tag", "a\rb"),
            ("X-Tag", "a\u{0}b"),
            ("Bad Name", "v"),
            ("Bad:Name", "v"),
            ("", "v"),
        ]
        for (name, value) in cases {
            let transport = MockTransport { _ in (Self.projectListData, makeHTTPResponse()) }
            let account = makeTestAccountClient(transport: transport)
            await assertUsage("\(name.debugDescription)=\(value.debugDescription)") {
                _ = try await account.projects.list(requestOptions: RequestOptions(headers: [name: value]))
            }
            XCTAssertEqual(transport.requests.count, 0)
        }
    }

    func testHeaderNamesDifferingOnlyByCaseRefusedBeforeAnyRequest() async {
        let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
        let account = makeTestAccountClient(transport: transport)
        await assertUsage("X-Trace/x-trace") {
            _ = try await account.projects.get(
                projectId: 1, requestOptions: RequestOptions(headers: ["X-Trace": "a", "x-trace": "b"]))
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    // MARK: - configure may not move the origin

    func testConfigureChangingTheOriginIsRefusedBeforeSending() async {
        let moves: [(String, @Sendable (inout URLRequest) -> Void)] = [
            ("host", { $0.url = URL(string: "https://evil.example/999999999/projects/1.json") }),
            ("scheme", { $0.url = URL(string: "http://3.basecampapi.com/999999999/projects/1.json") }),
            ("port", { $0.url = URL(string: "https://3.basecampapi.com:8443/999999999/projects/1.json") }),
            ("nil url", { $0.url = nil }),
        ]
        for (label, move) in moves {
            let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
            let account = makeTestAccountClient(transport: transport)
            await assertUsage(label) {
                _ = try await account.projects.get(projectId: 1, requestOptions: RequestOptions(configure: move))
            }
            XCTAssertEqual(transport.requests.count, 0, label)
        }
    }

    func testConfigureChangingTheMethodIsRefusedBeforeSending() async {
        let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
        let account = makeTestAccountClient(transport: transport)
        await assertUsage("method") {
            _ = try await account.projects.get(
                projectId: 1, requestOptions: RequestOptions(configure: { $0.httpMethod = "DELETE" }))
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testConfigureMayChangeEverythingButTheOrigin() async throws {
        let transport = MockTransport { _ in (Self.projectData, makeHTTPResponse()) }
        let account = makeTestAccountClient(transport: transport)

        // Same origin spelled differently (case, explicit default port) and a
        // new path are not a move.
        _ = try await account.projects.get(projectId: 1, requestOptions: RequestOptions { request in
            request.url = URL(string: "https://3.BasecampAPI.com:443/999999999/projects/1.json?x=1")
        })

        XCTAssertEqual(transport.lastRequest?.request.url?.query, "x=1")
    }

    func testConfigureMovingTheOriginOnARetryIsRefusedBeforeThatAttempt() async {
        CallCounter.reset()
        let transport = MockTransport { _ in
            (Data(), makeHTTPResponse(statusCode: 503, headers: ["Retry-After": "0"]))
        }
        let hooks = StartEndCounter()
        let account = makeTestAccountClient(transport: transport, enableRetry: true, hooks: hooks)
        let runs = Runs()
        let options = RequestOptions { request in
            if runs.next() == 2 { request.url = URL(string: "https://evil.example/") }
        }

        await assertUsage("retry") {
            _ = try await account.projects.get(projectId: 1, requestOptions: options)
        }
        XCTAssertEqual(transport.requests.count, 1, "the first attempt went out; the moved one did not")
        // The refused attempt never started: no unpaired request-start event.
        XCTAssertEqual(hooks.counts.starts, 1)
        XCTAssertEqual(hooks.counts.ends, 1)
    }

    func testConfigureMovingTheOriginOnAPageIsRefusedBeforeThatPage() async {
        let transport = MockTransport { _ in
            (Self.projectListData, makeHTTPResponse(headers: [
                "Link": "<https://3.basecampapi.com/999999999/projects.json?page=2>; rel=\"next\"",
            ]))
        }
        let account = makeTestAccountClient(transport: transport)
        let options = RequestOptions { request in
            if request.url?.query?.contains("page=2") == true {
                request.url = URL(string: "https://evil.example/999999999/projects.json?page=2")
            }
        }

        await assertUsage("page") {
            _ = try await account.projects.list(requestOptions: options)
        }
        XCTAssertEqual(transport.requests.count, 1, "page 1 went out; the moved page 2 did not")
    }

    // MARK: - ETag cache steps aside for a caller If-None-Match

    func testCallerIfNoneMatchBypassesTheETagCache() async throws {
        CallCounter.reset()
        let transport = MockTransport { request in
            transportCount(request) == 1
                ? (Self.projectData, makeHTTPResponse(headers: ["ETag": "\"sdk\""]))
                : (Data(), makeHTTPResponse(statusCode: 304))
        }
        let client = makeTestClient(transport: transport, enableCache: true)
        let account = client.forAccount("999999999")

        _ = try await account.projects.get(projectId: 1)   // primes the cache
        do {
            _ = try await account.projects.get(
                projectId: 1, requestOptions: RequestOptions(headers: ["If-None-Match": "\"mine\""]))
            XCTFail("a 304 to the caller's own conditional GET must not be answered from the store")
        } catch {
            // The 304 reaches the caller rather than the cached body.
        }

        let second = try XCTUnwrap(transport.lastRequest?.request)
        XCTAssertEqual(second.value(forHTTPHeaderField: "If-None-Match"), "\"mine\"")
    }

    // MARK: - Transport default

    func testTransportDefaultForwardsToDataForRequest() async throws {
        let transport = LegacyTransport()
        let client = BasecampClient(
            tokenProvider: StaticTokenProvider("test-token"),
            userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false),
            transport: transport)

        _ = try await client.forAccount("999999999").projects.get(
            projectId: 1, requestOptions: Self.options)

        XCTAssertEqual(transport.headers?["X-Request-Tag"], "tag")
    }

    // MARK: - Helpers

    private func assertUsage(
        _ label: String, file: StaticString = #filePath, line: UInt = #line,
        _ body: () async throws -> Void
    ) async {
        do {
            try await body()
            XCTFail("expected a usage error for \(label)", file: file, line: line)
        } catch let error as BasecampError {
            guard case .usage = error else {
                return XCTFail("expected usage for \(label), got \(error)", file: file, line: line)
            }
        } catch {
            XCTFail("expected BasecampError.usage for \(label), got \(error)", file: file, line: line)
        }
    }
}

/// Counts transport calls across a test's @Sendable handler.
private enum CallCounter {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var count = 0
    static func reset() { lock.withLock { count = 0 } }
    static func next() -> Int { lock.withLock { count += 1; return count } }
}

private func transportCount(_ request: URLRequest) -> Int { CallCounter.next() }

/// Counts request start and end events.
private final class StartEndCounter: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var starts = 0
    private var ends = 0
    var counts: (starts: Int, ends: Int) { lock.withLock { (starts, ends) } }
    func onRequestStart(_ info: RequestInfo) { lock.withLock { starts += 1 } }
    func onRequestEnd(_ info: RequestInfo, result: RequestResult) { lock.withLock { ends += 1 } }
}

/// Counts configure runs across a test's @Sendable closure.
private final class Runs: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func next() -> Int { lock.withLock { count += 1; return count } }
}

private final class SeenAuthorization: @unchecked Sendable {
    private let lock = NSLock()
    private var _values: [String?] = []
    var values: [String?] { lock.withLock { _values } }
    func append(_ value: String?) { lock.withLock { _values.append(value) } }
}

/// A transport written before request options existed: it implements only the
/// two original requirements, and must keep compiling and working.
private final class LegacyTransport: Transport, @unchecked Sendable {
    private let lock = NSLock()
    private var _headers: [String: String]?
    var headers: [String: String]? { lock.withLock { _headers } }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        lock.withLock { _headers = request.allHTTPHeaderFields }
        let json = """
        {"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
        "updated_at": "2025-01-01T00:00:00Z", "name": "P", \
        "url": "https://3.basecampapi.com/999999999/projects/1.json", \
        "app_url": "https://3.basecamp.com/999999999/projects/1", "people": {"team": {"count": 0, "sample": []}}}
        """
        return (Data(json.utf8), makeHTTPResponse())
    }

    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await data(for: request)
    }
}
