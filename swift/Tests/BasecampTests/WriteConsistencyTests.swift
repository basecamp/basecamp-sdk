import Foundation
import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// A clock the test moves by hand, in nanoseconds.
private final class ManualClock: @unchecked Sendable {
    private let lock = NSLock()
    private var now: UInt64 = 1_000_000_000_000
    var read: @Sendable () -> UInt64 { { [self] in lock.withLock { now } } }
    func advance(seconds: Double) { lock.withLock { now += UInt64(seconds * 1_000_000_000) } }
}

/// Scripted responses, served in order; the last repeats.
private final class Script: @unchecked Sendable {
    private let lock = NSLock()
    private var replies: [(Int, [String: String], String)]
    init(_ replies: [(Int, [String: String], String)]) { self.replies = replies }
    func next() -> (Int, [String: String], String) {
        lock.withLock { replies.count > 1 ? replies.removeFirst() : replies[0] }
    }
}

private let account = "999999999"
private let api = "https://3.basecampapi.com/\(account)"

private func project(_ id: Int = 1, name: String = "P") -> String {
    """
    {"id": \(id), "status": "active", "created_at": "2025-01-01T00:00:00Z", \
    "updated_at": "2025-01-01T00:00:00Z", "name": "\(name)", \
    "url": "\(api)/projects/\(id).json", "app_url": "https://3.basecamp.com/\(account)/projects/\(id)"}
    """
}

private func scripted(_ replies: [(Int, [String: String], String)]) -> MockTransport {
    let script = Script(replies)
    return MockTransport { request in
        let (status, headers, body) = script.next()
        var fields = headers
        if fields["Content-Type"] == nil { fields["Content-Type"] = "application/json" }
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!)
    }
}

private func header(_ request: MockTransport.RecordedRequest, _ name: String) -> String? {
    request.request.value(forHTTPHeaderField: name)
}

private let require = RequestOptions().with(FreshnessMode.Key.self, .require)

final class FreshAfterJarTests: XCTestCase {
    func testTokensExpireAfterFifteenSeconds() {
        let clock = ManualClock()
        let jar = FreshAfterJar(clock: clock.read)
        jar.capture("v1.a", builtAt: 0)
        clock.advance(seconds: 14.9)
        XCTAssertEqual(jar.tokens(), ["v1.a"])
        XCTAssertEqual(jar.requestHeader(), "v1.a")
        clock.advance(seconds: 0.1)
        XCTAssertEqual(jar.tokens(), [])
        XCTAssertNil(jar.requestHeader())
    }

    func testALaterRequestsTokenSupersedesWhatItsRequestSaw() {
        let jar = FreshAfterJar()
        jar.capture("v1.a", builtAt: jar.receivedCount)
        jar.capture("v1.b", builtAt: jar.receivedCount)
        XCTAssertEqual(jar.tokens(), ["v1.b"])
    }

    func testOverlappingWritesAnsweredInReverseOrderKeepBoth() {
        let jar = FreshAfterJar()
        let first = jar.receivedCount
        let second = jar.receivedCount
        // The second write's answer arrives first; neither request saw the other's token.
        jar.capture("v1.second", builtAt: second)
        jar.capture("v1.first", builtAt: first)
        XCTAssertEqual(jar.tokens(), ["v1.second", "v1.first"])
        XCTAssertEqual(jar.requestHeader(), "v1.second, v1.first")
    }

    func testKeepsTheNewestFourTokens() {
        let jar = FreshAfterJar()
        for i in 1...6 { jar.capture("v1.t\(i)", builtAt: 0) }
        XCTAssertEqual(jar.tokens(), ["v1.t3", "v1.t4", "v1.t5", "v1.t6"])
    }

    func testTheHeaderDropsTheOldestUntilItFitsIn2048Bytes() {
        let jar = FreshAfterJar()
        let big = (1...4).map { String(repeating: Character(String($0)), count: 512) }
        for token in big { jar.capture(token, builtAt: 0) }
        // Four 512-byte tokens and three separators are 2054 bytes: the oldest goes.
        let header = jar.requestHeader()
        XCTAssertEqual(header, big.dropFirst().joined(separator: ", "))
        XCTAssertLessThanOrEqual(header?.utf8.count ?? .max, 2048)
        XCTAssertEqual(jar.tokens().count, 4, "the cap trims what is sent, not what is held")
    }

    func testCaptureIgnoresAValueOutsideTheGrammar() {
        let jar = FreshAfterJar()
        for value in ["", "a b", "v1.a, v1.b", String(repeating: "a", count: 513), "tök"] {
            jar.capture(value, builtAt: 0)
        }
        jar.capture(nil, builtAt: 0)
        XCTAssertEqual(jar.tokens(), [])
    }

    func testAbsorbTokensAndClear() throws {
        let jar = FreshAfterJar()
        jar.capture("v1.a", builtAt: 0)
        try jar.absorb("v1.b")
        try jar.absorb("v1.a")
        XCTAssertEqual(jar.tokens(), ["v1.b", "v1.a"], "absorb supersedes nothing and dedupes")
        jar.clear()
        XCTAssertEqual(jar.tokens(), [])
    }

    func testAbsorbRefusesANonToken() {
        let jar = FreshAfterJar()
        for bad in ["", "two words", "v1.a,v1.b", String(repeating: "x", count: 513)] {
            XCTAssertThrowsError(try jar.absorb(bad)) { error in
                guard case .usage = error as? BasecampError else { return XCTFail("\(error) is not usage") }
            }
        }
        XCTAssertEqual(jar.tokens(), [])
    }
}

final class ReadYourWritesTests: XCTestCase {
    func testAWritesTokenRidesOnTheNextReadWithNoCache() async throws {
        let transport = scripted([
            (200, ["Fresh-After": "v1.w"], project()),
            (200, [:], project()),
        ])
        let client = makeTestClient(transport: transport)
        let projects = client.forAccount(account).projects
        _ = try await projects.update(projectId: 1, req: UpdateProjectRequest(name: "x"))
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.w"])
        _ = try await projects.get(projectId: 1)
        let write = transport.requests[0], read = transport.requests[1]
        XCTAssertNil(header(write, "Fresh-After"), "a write never carries tokens")
        XCTAssertEqual(header(read, "Fresh-After"), "v1.w")
        XCTAssertEqual(header(read, "Cache-Control"), "no-cache")
    }

    func testACallerHeaderReplacesTheSDKs() async throws {
        let transport = scripted([(200, [:], project())])
        let client = makeTestClient(transport: transport)
        try client.freshAfter.absorb("v1.w")
        _ = try await client.forAccount(account).projects.get(
            projectId: 1, requestOptions: RequestOptions(headers: ["Cache-Control": "max-age=0"]))
        XCTAssertEqual(header(transport.requests[0], "Cache-Control"), "max-age=0")
        XCTAssertEqual(header(transport.requests[0], "Fresh-After"), "v1.w")
    }

    func testOmitSendsNoTokenButStillCaptures() async throws {
        let transport = scripted([(200, ["Fresh-After": "v1.new"], project())])
        let client = makeTestClient(transport: transport)
        try client.freshAfter.absorb("v1.w")
        _ = try await client.forAccount(account).projects.get(
            projectId: 1, requestOptions: RequestOptions().with(FreshnessMode.Key.self, .omit))
        XCTAssertNil(header(transport.requests[0], "Fresh-After"))
        XCTAssertNil(header(transport.requests[0], "Cache-Control"))
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.new"])
    }

    func testNoTokenOffTheAPIOrigin() throws {
        let client = makeTestClient(transport: scripted([(200, [:], "")]))
        try client.freshAfter.absorb("v1.w")
        let request = try client.httpClient.makeRequest(
            OperationInfo(service: "T", operation: "T", resourceType: "t", isMutation: false),
            method: "GET", url: "https://elsewhere.example/x.json", body: nil, idempotent: true,
            requestOptions: RequestOptions(), kind: .page)
        XCTAssertNil(request.header("Fresh-After"))
    }

    func testFreshnessInvalidDropsTheTokensTheReadCarried() async throws {
        let transport = scripted([(200, ["Freshness": "invalid"], project())])
        let client = makeTestClient(transport: transport)
        try client.freshAfter.absorb("v1.a")
        try client.freshAfter.absorb("v1.b")
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(header(transport.requests[0], "Fresh-After"), "v1.a, v1.b")
        XCTAssertEqual(client.freshAfter.tokens(), [])
    }

    func testTheJarIsSharedByAccountClients() async throws {
        let transport = scripted([(200, ["Fresh-After": "v1.w"], project()), (200, [:], project())])
        let client = makeTestClient(transport: transport)
        _ = try await client.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "x"))
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(header(transport.requests[1], "Fresh-After"), "v1.w")
    }

    func testOverlappingWritesThroughTheClientKeepBothTokens() async throws {
        let transport = MockTransport { request in
            // The first write's answer arrives second.
            let first = request.url!.path.hasSuffix("/1.json")
            if first { try await Task.sleep(nanoseconds: 200_000_000) }
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "Fresh-After": first ? "v1.first" : "v1.second"])!
            return (Data(project(first ? 1 : 2).utf8), response)
        }
        let client = makeTestClient(transport: transport)
        let projects = client.forAccount(account).projects
        async let one = projects.update(projectId: 1, req: UpdateProjectRequest(name: "a"))
        try await Task.sleep(nanoseconds: 50_000_000)
        async let two = projects.update(projectId: 2, req: UpdateProjectRequest(name: "b"))
        _ = try await (one, two)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.second", "v1.first"])
    }

    func testACacheOnlyReadsTokenIsNeverCaptured() async throws {
        let transport = scripted([(200, ["ETag": "\"e1\"", "Fresh-After": "v1.stored"], project())])
        let client = makeTestClient(transport: transport, enableCache: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        client.freshAfter.clear()
        _ = try await projects.get(projectId: 1, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(client.freshAfter.tokens(), [], "a stored answer's token is not a new write")
    }

    func testRequireFailsAReadNotMarkedFresh() async throws {
        for (freshness, expected) in [
            ("stale", NotConfirmedError.Freshness.stale), ("invalid", .invalid), (nil, .unknown),
        ] {
            let headers = freshness.map { ["Freshness": $0] } ?? [:]
            let client = makeTestClient(transport: scripted([(200, headers, project())]))
            do {
                _ = try await client.forAccount(account).projects.get(projectId: 1, requestOptions: require)
                XCTFail("a \(freshness ?? "no") Freshness read passed require")
            } catch let error as NotConfirmedError {
                XCTAssertEqual(error, NotConfirmedError(freshness: expected, httpStatus: 200))
                XCTAssertFalse(error.isRetryable)
            }
        }
        let fresh = makeTestClient(transport: scripted([(200, ["Freshness": "fresh"], project())]))
        _ = try await fresh.forAccount(account).projects.get(projectId: 1, requestOptions: require)
    }

    func testRequireFailsACacheOnlyRead() async throws {
        let client = makeTestClient(transport: scripted([(200, ["ETag": "\"e1\""], project())]), enableCache: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        do {
            _ = try await projects.get(
                projectId: 1, requestOptions: require.with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("a cache-only read passed require")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error.freshness, .unknown)
        }
    }

    func testRequireOnAWalkFailsOnTheFirstPageNotFresh() async throws {
        let next = "<\(api)/projects.json?page=2>; rel=\"next\""
        let transport = scripted([
            (200, ["Freshness": "fresh", "Link": next], "[\(project(1))]"),
            (200, ["Freshness": "stale", "Link": "<\(api)/projects.json?page=3>; rel=\"next\""], "[\(project(2))]"),
            (200, ["Freshness": "fresh"], "[\(project(3))]"),
        ])
        let client = makeTestClient(transport: transport)
        do {
            _ = try await client.forAccount(account).projects.list(requestOptions: require)
            XCTFail("a walk with a stale page passed require")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error.freshness, .stale)
        }
        XCTAssertEqual(transport.requests.count, 2, "the walk stops at the first page not fresh")
    }

    func testAStaleAnswerIsReturnedButNotStored() async throws {
        let transport = scripted([
            (200, ["ETag": "\"e1\""], project(name: "Old")),
            (200, ["ETag": "\"e2\"", "Freshness": "stale"], project(name: "Stale")),
        ])
        let client = makeTestClient(transport: transport, enableCache: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        let stale = try await projects.get(projectId: 1)
        XCTAssertEqual(stale.name, "Stale")
        let cached = try await projects.get(
            projectId: 1, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertEqual(cached.name, "Old", "the entry held before the stale answer stays")
    }

    func testAStale304AnswersFromTheEntryAndStoresNothingBack() async throws {
        // X-Total-Count is a header a revalidation merges into the entry:
        // a stale 304 must leave the entry's own.
        let transport = scripted([
            (200, ["ETag": "\"e1\"", "X-Total-Count": "1"], project(name: "Stored")),
            (304, ["ETag": "\"e1\"", "Freshness": "stale", "X-Total-Count": "2"], ""),
        ])
        let client = makeTestClient(transport: transport, enableCache: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        let answered = try await projects.get(projectId: 1)
        XCTAssertEqual(answered.name, "Stored")
        XCTAssertEqual(transport.requests.count, 2)
        let (_, stored) = try await client.httpClient.performRequest(
            method: "GET", url: "\(api)/projects/1.json",
            requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertEqual(stored.value(forHTTPHeaderField: "X-Total-Count"), "1", "the stale 304 was stored back")
        XCTAssertEqual(transport.requests.count, 2)
    }

    func testAFresh304IsStoredBack() async throws {
        // The control for the test above: the same exchange without
        // Freshness: stale merges, so that test fails if the rule goes.
        let transport = scripted([
            (200, ["ETag": "\"e1\"", "X-Total-Count": "1"], project(name: "Stored")),
            (304, ["ETag": "\"e1\"", "X-Total-Count": "2"], ""),
        ])
        let client = makeTestClient(transport: transport, enableCache: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        _ = try await projects.get(projectId: 1)
        let (_, stored) = try await client.httpClient.performRequest(
            method: "GET", url: "\(api)/projects/1.json",
            requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertEqual(stored.value(forHTTPHeaderField: "X-Total-Count"), "2")
    }

    func testTheSDKsHeadersDoNotMakeTheStoreStepAside() async throws {
        let transport = scripted([(200, ["ETag": "\"e1\""], project()), (304, ["ETag": "\"e1\""], "")])
        let client = makeTestClient(transport: transport, enableCache: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        try client.freshAfter.absorb("v1.w")
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(header(transport.requests[1], "If-None-Match"), "\"e1\"", "the tokened read still revalidates")
        XCTAssertEqual(header(transport.requests[1], "Fresh-After"), "v1.w")
    }
}

final class IdempotencyKeyTests: XCTestCase {
    private static let uuidKey = try! NSRegularExpression(
        pattern: #"^"[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"$"#)

    private func isMinted(_ key: String?) -> Bool {
        guard let key else { return false }
        return Self.uuidKey.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)) != nil
    }

    func testANonIdempotentPOSTCarriesAMintedKeyAndOthersDoNot() async throws {
        let transport = scripted([(201, [:], project())])
        let client = makeTestClient(transport: transport)
        let projects = client.forAccount(account).projects
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        _ = try await projects.create(req: CreateProjectRequest(name: "b"))
        _ = try await projects.update(projectId: 1, req: UpdateProjectRequest(name: "c"))
        _ = try await projects.get(projectId: 1)
        let keys = transport.requests.map { header($0, "Idempotency-Key") }
        XCTAssertTrue(isMinted(keys[0]), "\(keys[0] ?? "nil") is not a quoted lowercase UUIDv4")
        XCTAssertTrue(isMinted(keys[1]))
        XCTAssertNotEqual(keys[0], keys[1], "each call mints its own")
        XCTAssertNil(keys[2], "a PUT is idempotent already")
        XCTAssertNil(keys[3])
    }

    func testACallersKeyIsSentAsGiven() async throws {
        let transport = scripted([(201, [:], project())])
        let client = makeTestClient(transport: transport)
        _ = try await client.forAccount(account).projects.create(
            req: CreateProjectRequest(name: "a"),
            requestOptions: RequestOptions(headers: ["Idempotency-Key": "\"persisted-1\""]))
        XCTAssertEqual(header(transport.requests[0], "Idempotency-Key"), "\"persisted-1\"")
    }

    func testACallersBareKeyIsSentAsGiven() async throws {
        let transport = scripted([(201, [:], project())])
        let client = makeTestClient(transport: transport)
        let bare = "8c1f2a4e-1b2c-4d5e-8f90-123456789abc"
        _ = try await client.forAccount(account).projects.create(
            req: CreateProjectRequest(name: "a"),
            requestOptions: RequestOptions(headers: ["Idempotency-Key": bare]))
        XCTAssertEqual(header(transport.requests[0], "Idempotency-Key"), bare, "neither quoted nor unquoted")
    }

    func testAKeyNoHeaderCanCarryIsRefusedBeforeSending() async throws {
        let transport = scripted([(200, [:], project())])
        let client = makeTestClient(transport: transport)
        for bad in ["", String(repeating: "a", count: 258), "tab\there", "del\u{7F}", "caf\u{E9}"] {
            do {
                _ = try await client.forAccount(account).projects.get(
                    projectId: 1, requestOptions: RequestOptions(headers: ["idempotency-key": bad]))
                XCTFail("\(bad) was sent")
            } catch let error as BasecampError {
                guard case .usage = error else { return XCTFail("\(error) is not usage") }
            }
        }
        XCTAssertEqual(transport.requests.count, 0)
        // The bounds: 257 characters, and the whole printable range, pass.
        XCTAssertTrue(IdempotencyKey.isValid(String(repeating: "a", count: 257)))
        XCTAssertTrue(IdempotencyKey.isValid(" !\"\\~"))
        XCTAssertTrue(IdempotencyKey.isValid("x"))
    }

    func testAnUnconfirmedPOSTIsSentOnce() async throws {
        let transport = scripted([(503, [:], "{}"), (201, [:], project())])
        let client = makeTestClient(transport: transport, enableRetry: true)
        do {
            _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
            XCTFail("the 503 was retried")
        } catch is BasecampError {}
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testAConfirmedOperationRetriesWithTheSameKeyAndConfirmationIsShared() async throws {
        let script = Script([
            (201, ["Idempotency-Key-Honored": "?1"], project()),
            (503, ["Retry-After": "1"], "{}"),
            (201, [:], project()),
        ])
        let transport = MockTransport { request in
            let (status, headers, body) = script.next()
            var fields = headers
            fields["Content-Type"] = "application/json"
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        // A second account client of the same client sees the confirmation.
        _ = try await client.forAccount("111").projects.create(req: CreateProjectRequest(name: "b"))
        XCTAssertEqual(transport.requests.count, 3, "the confirmed POST's 503 was retried")
        let keys = transport.requests.map { header($0, "Idempotency-Key") }
        XCTAssertEqual(keys[1], keys[2], "one key across the retry: minted outside the loop")
        XCTAssertNotEqual(keys[0], keys[1])
    }

    func testAnExactEchoConfirms() async throws {
        let transport = MockTransport { request in
            let key = request.value(forHTTPHeaderField: "Idempotency-Key") ?? ""
            return (Data(project().utf8), HTTPURLResponse(
                url: request.url!, statusCode: 201, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "Idempotency-Key": key])!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertTrue(client.httpClient.idempotencyConfirmations.contains("CreateProject"))
        XCTAssertFalse(client.httpClient.idempotencyConfirmations.contains("CreateTodo"))
    }

    func testAConfirmingConflictIsRetriedAfterRetryAfter() async throws {
        let script = Script([
            (201, ["Idempotency-Key-Honored": "?1"], project()),
            (409, ["Idempotency-Key-Honored": "?1", "Retry-After": "1"], "{}"),
            (201, [:], project()),
        ])
        let transport = MockTransport { request in
            let (status, headers, body) = script.next()
            var fields = headers
            fields["Content-Type"] = "application/json"
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        let start = Date()
        _ = try await projects.create(req: CreateProjectRequest(name: "b"))
        XCTAssertEqual(transport.requests.count, 3)
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(start), 0.9, "Retry-After was honoured")
    }

    func testAnUnconfirmingConflictIsNotRetried() async throws {
        let script = Script([
            (201, ["Idempotency-Key-Honored": "?1"], project()),
            (409, [:], "{}"),
        ])
        let transport = MockTransport { request in
            let (status, headers, body) = script.next()
            var fields = headers
            fields["Content-Type"] = "application/json"
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        do {
            _ = try await projects.create(req: CreateProjectRequest(name: "b"))
            XCTFail("the 409 succeeded")
        } catch is BasecampError {}
        XCTAssertEqual(transport.requests.count, 2)
    }

    func testAnAppExecutorSeesAConfirmedPOSTAsIdempotent() async throws {
        let seen = Recorder()
        let executor = RecordingExecutor(seen: seen)
        let client = try BasecampClient(
            executor: executor, userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true))
        let projects = client.forAccount(account).projects
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        _ = try await projects.create(req: CreateProjectRequest(name: "b"))
        let requests = seen.all
        XCTAssertFalse(requests[0].idempotent)
        XCTAssertEqual(requests[0].retryPolicy.maxAttempts, 1)
        XCTAssertTrue(requests[1].idempotent)
        XCTAssertGreaterThan(requests[1].retryPolicy.maxAttempts, 1)
    }
}

private final class Recorder: @unchecked Sendable {
    private let lock = NSLock()
    private var requests: [ExecutorRequest] = []
    func add(_ request: ExecutorRequest) { lock.withLock { requests.append(request) } }
    var all: [ExecutorRequest] { lock.withLock { requests } }
}

private struct RecordingExecutor: RequestExecutor {
    let seen: Recorder
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        seen.add(request)
        return ExecutorResponse(
            status: 201, headers: ["Content-Type": "application/json", "Idempotency-Key-Honored": "?1"],
            body: Data(project().utf8), url: request.url)
    }
}

/// SPEC §13 "Capture", "Confirmation": a response another origin answered
/// (here a redirect the transport followed off the API origin) is neither
/// captured, judged nor taken as confirmation.
final class ForeignOriginTests: XCTestCase {
    private func foreign(_ status: Int, _ headers: [String: String], _ body: String) -> MockTransport {
        MockTransport { _ in
            var fields = headers
            fields["Content-Type"] = "application/json"
            return (Data(body.utf8), HTTPURLResponse(
                url: URL(string: "https://storage.example.com/elsewhere.json")!, statusCode: status,
                httpVersion: "HTTP/1.1", headerFields: fields)!)
        }
    }

    func testAForeignAnswersTokenIsNotCapturedNorItsInvalidJudged() async throws {
        let client = makeTestClient(transport: foreign(200, ["Fresh-After": "v1.foreign", "Freshness": "invalid"], project()))
        try client.freshAfter.absorb("v1.mine")
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.mine"])
    }

    func testAForeignAnswerConfirmsNoKey() async throws {
        let client = makeTestClient(transport: foreign(201, ["Idempotency-Key-Honored": "?1"], project()), enableRetry: true)
        _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertFalse(client.httpClient.idempotencyConfirmations.contains("CreateProject"))
    }

    func testRequireTreatsAForeignFreshAsUnknown() async throws {
        let client = makeTestClient(transport: foreign(200, ["Freshness": "fresh"], project()))
        do {
            _ = try await client.forAccount(account).projects.get(projectId: 1, requestOptions: require)
            XCTFail("another origin's Freshness: fresh passed require")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error.freshness, .unknown)
        }
    }

    func testTheSameAnswersOnTheAPIOriginDoCount() async throws {
        // The control: the tests above fail for the origin alone.
        let client = makeTestClient(transport: scripted([(201, ["Fresh-After": "v1.api", "Idempotency-Key-Honored": "?1"], project())]))
        _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.api"])
        XCTAssertTrue(client.httpClient.idempotencyConfirmations.contains("CreateProject"))
    }
}

/// A 304 the ETag store answers reaches the caller as the stored 200 under
/// the 304's own headers: its Freshness and Fresh-After are judged and
/// captured as the server sent them, and nothing the entry kept from the
/// first 200 is read as new.
final class NotModifiedConsistencyTests: XCTestCase {
    private let first: (Int, [String: String], String) = (200, ["ETag": "\"e1\"", "Fresh-After": "v1.old", "Freshness": "fresh"], project())

    private func client(_ notModified: [String: String]) -> (BasecampClient, MockTransport) {
        var headers = notModified
        headers["ETag"] = "\"e1\""
        let transport = scripted([first, (304, headers, "")])
        return (makeTestClient(transport: transport, enableCache: true), transport)
    }

    func testARequireReadAnsweredAFresh304Succeeds() async throws {
        let (client, transport) = client(["Freshness": "fresh"])
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        _ = try await projects.get(projectId: 1, requestOptions: require)
        XCTAssertEqual(header(transport.requests[1], "If-None-Match"), "\"e1\"")
    }

    func testARequireReadAnsweredAStale304FailsStale() async throws {
        let (client, _) = client(["Freshness": "stale"])
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        do {
            _ = try await projects.get(projectId: 1, requestOptions: require)
            XCTFail("a stale 304 passed require")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error, NotConfirmedError(freshness: .stale, httpStatus: 200))
        }
    }

    func testARequireReadAnsweredA304WithoutFreshnessIsUnknownNotTheEntrysFresh() async throws {
        // The first 200 said fresh; the 304 says nothing, and the entry's
        // old answer must not stand in for it.
        let (client, _) = client([:])
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        do {
            _ = try await projects.get(projectId: 1, requestOptions: require)
            XCTFail("the stored 200's Freshness answered for the 304")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error.freshness, .unknown)
        }
    }

    func testAnInvalid304DropsTheTokensTheReadCarried() async throws {
        let (client, transport) = client(["Freshness": "invalid"])
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.old"])
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(header(transport.requests[1], "Fresh-After"), "v1.old")
        XCTAssertEqual(client.freshAfter.tokens(), [])
    }

    func testA304sTokenIsCaptured() async throws {
        let (client, _) = client(["Fresh-After": "v1.new"])
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.new"])
    }

    func testThroughADefaultExecutorWithItsStore() async throws {
        // The app-executor path: the 304's headers reach the client through
        // ExecutorResponse.headers.
        let transport = scripted([first, (304, ["ETag": "\"e1\"", "Freshness": "stale", "Fresh-After": "v1.new"], "")])
        let executor = DefaultExecutor(
            accessToken: "t", userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableCache: true), transport: transport)
        let client = try BasecampClient(
            executor: executor, userAgent: "t", config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        do {
            _ = try await projects.get(projectId: 1, requestOptions: require)
            XCTFail("a stale 304 passed require through the executor")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error.freshness, .stale)
        }
        XCTAssertEqual(header(transport.requests[1], "If-None-Match"), "\"e1\"")
        XCTAssertEqual(header(transport.requests[1], "Fresh-After"), "v1.old")
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.new"])
    }

    func testObserveUnderRequireEmitsOnlyTheConfirmedNetworkRead() async throws {
        // The cache pass is a cache-only read, which require always fails;
        // observe swallows a failed cache pass, so only the network emits.
        let (client, _) = client(["Freshness": "fresh"])
        let accountClient = client.forAccount(account)
        _ = try await accountClient.projects.get(projectId: 1)
        var sources: [Observed<Project>.Source] = []
        for try await emission in accountClient.observe(requestOptions: require, { options in
            try await accountClient.projects.get(projectId: 1, requestOptions: options)
        }) { sources.append(emission.source) }
        XCTAssertEqual(sources, [.network])
    }
}
