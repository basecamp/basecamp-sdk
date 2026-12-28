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
    "url": "\(api)/projects/\(id).json", "app_url": "https://3.basecamp.com/\(account)/projects/\(id)", "people": {"team": {"count": 0, "sample": []}}}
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
        jar.capture("v1.a")
        clock.advance(seconds: 14.9)
        XCTAssertEqual(jar.tokens(), ["v1.a"])
        XCTAssertEqual(jar.requestHeader(), "v1.a")
        clock.advance(seconds: 0.1)
        XCTAssertEqual(jar.tokens(), [])
        XCTAssertNil(jar.requestHeader())
    }

    func testALaterTokenReplacesNoEarlierOne() {
        let jar = FreshAfterJar()
        jar.capture("v1.a")
        jar.capture("v1.b")
        XCTAssertEqual(jar.tokens(), ["v1.a", "v1.b"])
    }

    func testOverlappingWritesAnsweredInReverseOrderKeepBoth() {
        let jar = FreshAfterJar()
        // The second write's answer arrives first.
        jar.capture("v1.second")
        jar.capture("v1.first")
        XCTAssertEqual(jar.tokens(), ["v1.second", "v1.first"])
        XCTAssertEqual(jar.requestHeader(), "v1.second, v1.first")
    }

    func testKeepsTheNewestFourTokens() {
        let jar = FreshAfterJar()
        for i in 1...6 { jar.capture("v1.t\(i)") }
        XCTAssertEqual(jar.tokens(), ["v1.t3", "v1.t4", "v1.t5", "v1.t6"])
    }

    func testTheHeaderDropsTheOldestUntilItFitsIn2048Bytes() {
        let jar = FreshAfterJar()
        let big = (1...4).map { String(repeating: Character(String($0)), count: 512) }
        for token in big { jar.capture(token) }
        // Four 512-byte tokens and three separators are 2054 bytes: the oldest goes.
        let header = jar.requestHeader()
        XCTAssertEqual(header, big.dropFirst().joined(separator: ", "))
        XCTAssertLessThanOrEqual(header?.utf8.count ?? .max, 2048)
        XCTAssertEqual(jar.tokens().count, 4, "the cap trims what is sent, not what is held")
    }

    func testCaptureIgnoresAValueOutsideTheGrammar() {
        let jar = FreshAfterJar()
        for value in ["", "a b", "v1.a, v1.b", String(repeating: "a", count: 513), "tök"] {
            jar.capture(value)
        }
        jar.capture(nil)
        XCTAssertEqual(jar.tokens(), [])
    }

    func testAbsorbTokensAndClear() throws {
        let jar = FreshAfterJar()
        jar.capture("v1.a")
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
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.w", "v1.new"])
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

    func testAnUnrecognisedFreshnessDropsNothing() async throws {
        let transport = scripted([(200, ["Freshness": "invalid"], project())])
        let client = makeTestClient(transport: transport)
        try client.freshAfter.absorb("v1.a")
        try client.freshAfter.absorb("v1.b")
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(header(transport.requests[0], "Fresh-After"), "v1.a, v1.b")
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.a", "v1.b"])
    }

    func testTheJarIsSharedByAccountClients() async throws {
        let transport = scripted([(200, ["Fresh-After": "v1.w"], project()), (200, [:], project())])
        let client = makeTestClient(transport: transport)
        _ = try await client.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "x"))
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(header(transport.requests[1], "Fresh-After"), "v1.w")
    }

    func testOverlappingWritesThroughTheClientKeepBothTokens() async throws {
        let firstSent = AsyncStream<Void>.makeStream()
        let secondDone = AsyncStream<Void>.makeStream()
        let transport = MockTransport { request in
            // The first write's answer arrives once the second write is done.
            let first = request.url!.path.hasSuffix("/1.json")
            if first {
                firstSent.continuation.finish()
                for await _ in secondDone.stream {}
            }
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "Fresh-After": first ? "v1.first" : "v1.second"])!
            return (Data(project(first ? 1 : 2).utf8), response)
        }
        let client = makeTestClient(transport: transport)
        let projects = client.forAccount(account).projects
        async let one = projects.update(projectId: 1, req: UpdateProjectRequest(name: "a"))
        for await _ in firstSent.stream {}
        _ = try await projects.update(projectId: 2, req: UpdateProjectRequest(name: "b"))
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.second"], "the first write is still waiting for its answer")
        secondDone.continuation.finish()
        _ = try await one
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
            ("stale", NotConfirmedError.Freshness.stale), ("invalid", .unknown), (nil, .unknown),
        ] {
            let headers = freshness.map { ["Freshness": $0] } ?? [:]
            let client = makeTestClient(transport: scripted([(200, headers, project())]))
            do {
                _ = try await client.forAccount(account).projects.get(projectId: 1, requestOptions: require)
                XCTFail("a \(freshness ?? "no") Freshness read passed require")
            } catch let error as NotConfirmedError {
                XCTAssertEqual(error, NotConfirmedError(freshness: expected, httpStatus: 200))
                XCTAssertFalse(error.isRetryable)
                XCTAssertEqual(error.exitCode, 7, "api_error's, as SPEC §13 says where errors carry one")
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
    private static let uuidV7Key = try! NSRegularExpression(
        pattern: #"^"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"$"#)

    private func isMinted(_ key: String?) -> Bool {
        guard let key else { return false }
        return Self.uuidV7Key.firstMatch(in: key, range: NSRange(key.startIndex..., in: key)) != nil
    }

    private func status(_ client: BasecampClient) -> IdempotencySupport.State {
        client.httpClient.idempotencySupport.state
    }

    private let refusal = { (code: String) in #"{"error": "Idempotency refusal", "code": "\#(code)"}"# }

    // MARK: The key

    func testAMintedKeyIsAUUIDv7CarryingItsMintTime() {
        // 2024-07-18T…: 0x0190_c0de_1234 ms since the epoch.
        let ms: UInt64 = 0x0190_C0DE_1234
        let now = Date(timeIntervalSince1970: Double(ms) / 1000)
        let key = IdempotencyKey.mint(now: now) { bytes in
            for i in bytes.indices { bytes[i] = 0xFF }
        }
        // The time, then version 7 over 0xfff, variant 10 over 0x3f…, then the random rest.
        XCTAssertEqual(key, "\"0190c0de-1234-7fff-bfff-ffffffffffff\"")
        let zero = IdempotencyKey.mint(now: now) { bytes in
            for i in bytes.indices { bytes[i] = 0x00 }
        }
        XCTAssertEqual(zero, "\"0190c0de-1234-7000-8000-000000000000\"")
        XCTAssertTrue(isMinted(IdempotencyKey.mint()))

        // The first 48 bits are the mint time in Unix milliseconds.
        let before = UInt64(Date().timeIntervalSince1970 * 1000)
        let fresh = IdempotencyKey.mint()
        let after = UInt64(Date().timeIntervalSince1970 * 1000)
        let hex = fresh.dropFirst().prefix(13).replacingOccurrences(of: "-", with: "")
        let minted = UInt64(hex, radix: 16)!
        XCTAssertTrue((before...after).contains(minted), "\(minted) outside \(before)...\(after)")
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
        XCTAssertTrue(isMinted(keys[0]), "\(keys[0] ?? "nil") is not a quoted lowercase UUIDv7")
        XCTAssertTrue(isMinted(keys[1]))
        XCTAssertNotEqual(keys[0], keys[1], "each call mints its own")
        XCTAssertNil(keys[2], "a PUT is idempotent already")
        XCTAssertNil(keys[3])
    }

    /// An app's own service, for an endpoint the SDK has no method for.
    private struct Widget: Decodable, Sendable, Equatable { let id: Int }
    private final class WidgetsService: BaseService, @unchecked Sendable {
        func create() async throws -> Widget? {
            try await request(
                OperationInfo(service: "Widgets", operation: "CreateWidget", resourceType: "widget", isMutation: true),
                method: "POST", path: "/widgets.json")
        }

        func preparedCreate() async throws -> PreparedRequest<Widget?> {
            try await prepare(
                OperationInfo(service: "Widgets", operation: "CreateWidget", resourceType: "widget", isMutation: true),
                method: "POST", path: "/widgets.json", requestBody: nil)
        }

        func required() async throws -> Widget {
            try await request(
                OperationInfo(service: "Widgets", operation: "GetWidget", resourceType: "widget", isMutation: false),
                method: "GET", path: "/widgets/1.json")
        }
    }

    func testACreateTheAppNamesItselfIsKeyedLikeAnyOther() async throws {
        let transport = scripted([(201, [:], #"{"id": 1}"#)])
        let widget = try await WidgetsService(accountClient: makeTestClient(transport: transport).forAccount(account)).create()
        XCTAssertEqual(widget, Widget(id: 1))
        XCTAssertTrue(isMinted(header(transport.requests[0], "Idempotency-Key")))
    }

    func testAnEmptyAnswerIsNilWhereTheResultIsOptionalAndAnErrorWhereItIsNot() async throws {
        let widgets = WidgetsService(accountClient: makeTestClient(transport: scripted([(204, [:], "")])).forAccount(account))
        let widget = try await widgets.create()
        XCTAssertNil(widget)
        let prepared = try await widgets.preparedCreate()
        XCTAssertNil(try prepared.decode(status: 204, headers: [:], body: Data()))
        do {
            _ = try await widgets.required()
            XCTFail("an empty body is not a Widget")
        } catch let error as BasecampError {
            XCTAssertNotNil(error.decodeFailure)
        }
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
        let bare = "00000000-0000-4000-8000-000000000002"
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

    // MARK: Support, per origin

    func testACreateIsSentOnceWhileSupportIsUnknown() async throws {
        let transport = scripted([(503, [:], "{}"), (201, [:], project())])
        let client = makeTestClient(transport: transport, enableRetry: true)
        do {
            _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
            XCTFail("the 503 was retried")
        } catch is BasecampError {}
        XCTAssertEqual(transport.requests.count, 1, "a 503 is no ambiguity: no probe either")
        XCTAssertEqual(status(client), .unknown, "an error without the header says nothing")
    }

    func testAnyResponseAdvertisingSetsSupportSharedByAccountClientsAndOneKeyRidesEveryRetry() async throws {
        let transport = scripted([
            (404, ["Idempotency-Key-Honored": "?1"], #"{"error": "gone"}"#),
            (503, ["Retry-After": "0"], "{}"),
            (201, [:], project()),
        ])
        let client = makeTestClient(transport: transport, enableRetry: true)
        // Any request, any status: a GET's 404 advertises for the origin.
        _ = try? await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(status(client), .honoured)
        // Another account client of the same client reads the same support.
        _ = try await client.forAccount("111").projects.create(req: CreateProjectRequest(name: "b"))
        XCTAssertEqual(transport.requests.count, 3, "the honoured create's 503 was retried")
        let keys = transport.requests.map { header($0, "Idempotency-Key") }
        XCTAssertTrue(isMinted(keys[1]))
        XCTAssertEqual(keys[1], keys[2], "one key across the retry: minted outside the loop")
    }

    func testA2xxWithoutTheHeaderWithdrawsSupport() async throws {
        let transport = scripted([
            (200, ["Idempotency-Key-Honored": "?1"], project()),
            (200, [:], project()),
            (503, [:], "{}"),
        ])
        let client = makeTestClient(transport: transport, enableRetry: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(status(client), .honoured)
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(status(client), .notHonoured)
        do {
            _ = try await projects.create(req: CreateProjectRequest(name: "a"))
            XCTFail("the 503 was retried")
        } catch is BasecampError {}
        XCTAssertEqual(transport.requests.count, 3, "no retry, and no probe once support is known")
    }

    func testARevalidated304NeitherWithdrawsNorFailsToSet() async throws {
        let transport = scripted([
            (200, ["ETag": "\"e1\"", "Idempotency-Key-Honored": "?1"], project()),
            (304, ["ETag": "\"e1\""], ""),
            (304, ["ETag": "\"e1\"", "Idempotency-Key-Honored": "?1"], ""),
        ])
        let client = makeTestClient(transport: transport, enableCache: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(status(client), .honoured, "a 304 replays an old response's headers: it withdraws nothing")
        client.httpClient.idempotencySupport.observe(status: 200, honoredHeader: nil)
        XCTAssertEqual(status(client), .notHonoured)
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(status(client), .honoured, "a 304 that advertises sets it")
    }

    // MARK: The probe

    func testALostResponseSendsOneProbeWithNoFreshAfterAndNoKeyThenTheCreatesErrorWhenItDoesNotAdvertise() async throws {
        let transport = MockTransport { request in
            if request.httpMethod == "POST" { throw URLError(.networkConnectionLost) }
            return (Data(#"{"id": 1, "name": "Me"}"#.utf8), HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "Fresh-After": "v1.probe"])!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        try client.freshAfter.absorb("v1.mine")
        do {
            _ = try await client.forAccount(account).projects.create(
                req: CreateProjectRequest(name: "a"), requestOptions: RequestOptions(headers: ["X-Trace": "t"]))
            XCTFail("the lost create succeeded")
        } catch let error as BasecampError {
            guard case .network = error else { return XCTFail("\(error) is not network") }
        }
        XCTAssertEqual(transport.requests.count, 2)
        let probe = transport.requests[1].request
        XCTAssertEqual(probe.httpMethod, "GET")
        XCTAssertEqual(probe.url?.path, "/\(account)/my/profile.json")
        XCTAssertNil(probe.value(forHTTPHeaderField: "Fresh-After"), "the probe sends no Fresh-After")
        XCTAssertNil(probe.value(forHTTPHeaderField: "Idempotency-Key"))
        XCTAssertNil(probe.value(forHTTPHeaderField: "X-Trace"), "none of the call's options")
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.mine"], "the probe captures nothing but support")
        XCTAssertEqual(status(client), .notHonoured)
    }

    func testA500SendsNoProbe() async throws {
        let transport = scripted([(500, [:], #"{"error": "boom"}"#), (502, [:], "{}"), (504, [:], "{}")])
        let client = makeTestClient(transport: transport, enableRetry: true)
        // A 5xx is the server's answer, not a lost response: an honoured
        // origin would resend only its retry block's statuses, so a probe
        // could never lead to a resend (SPEC §13 "Probe on ambiguity").
        for name in ["a", "b", "c"] {
            do {
                _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: name))
                XCTFail("the 5xx succeeded")
            } catch let error as BasecampError {
                XCTAssertNotNil(error.httpStatusCode, "the create's own failure, unchanged")
            }
        }
        XCTAssertEqual(transport.requests.map { $0.request.httpMethod }, ["POST", "POST", "POST"])
        XCTAssertEqual(status(client), .unknown)
    }

    func testALostResponseProbedHonouredIsResentWithOneKey() async throws {
        let calls = Script([(0, [:], "lost"), (200, ["Idempotency-Key-Honored": "?1"], "{}"), (201, [:], project())])
        let transport = MockTransport { request in
            let (status, headers, body) = calls.next()
            if body == "lost" { throw URLError(.timedOut) }
            var fields = headers
            fields["Content-Type"] = "application/json"
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields)!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        let requests = transport.requests
        XCTAssertEqual(requests.map { $0.request.httpMethod }, ["POST", "GET", "POST"])
        XCTAssertEqual(header(requests[0], "Idempotency-Key"), header(requests[2], "Idempotency-Key"))
    }

    func testAFailureToConnectSendsNoProbe() async throws {
        for code in [URLError.Code.cannotConnectToHost, .cannotFindHost, .notConnectedToInternet] {
            let transport = MockTransport { _ in throw URLError(code) }
            let client = makeTestClient(transport: transport, enableRetry: true)
            _ = try? await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
            XCTAssertEqual(transport.requests.count, 1, "\(code): nothing was sent")
        }
    }

    func testNoProbeWhenTheCallCouldNotResend() async throws {
        // Retries off: nothing the probe learns could resend this create.
        let lost = MockTransport { _ in throw URLError(.networkConnectionLost) }
        let noRetry = makeTestClient(transport: lost, enableRetry: false)
        _ = try? await noRetry.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(lost.requests.count, 1, "retries off: no probe")

        // One attempt: no resend could follow, so nothing to probe for.
        let oneShot = MockTransport { _ in throw URLError(.networkConnectionLost) }
        let single = makeTestClient(transport: oneShot, enableRetry: true)
        let url = "\(single.config.baseURL)/\(account)/projects.json"
        _ = try? await single.httpClient.performRequest(
            method: "POST", url: url, body: Data("{}".utf8), contentType: "application/json",
            retryConfig: RetryConfig(maxAttempts: 1, baseDelayMs: 0, backoff: .constant, retryOn: [503]),
            keyedCreate: true)
        XCTAssertEqual(oneShot.requests.count, 1, "one attempt: no probe")

        // The caller's cancellation spends the call's time: surfaced at once.
        let cancelled = MockTransport { _ in throw CancellationError() }
        let client = makeTestClient(transport: cancelled, enableRetry: true)
        _ = try? await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(cancelled.requests.count, 1, "cancelled: no probe")

        let lostInTask = MockTransport { _ in throw URLError(.networkConnectionLost) }
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            _ = try? await makeTestClient(transport: lostInTask, enableRetry: true)
                .forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        }
        await task.value
        XCTAssertFalse(lostInTask.requests.contains { $0.request.httpMethod == "GET" },
                       "a cancelled call's lost create sends no probe")

        // A timed-out attempt leaves the call its time: it probes.
        let timedOut = MockTransport { _ in throw URLError(.timedOut) }
        let probing = makeTestClient(transport: timedOut, enableRetry: true)
        _ = try? await probing.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(timedOut.requests.map { $0.request.httpMethod }, ["POST", "GET"])
    }

    func testAnAppExecutorIsNeverProbedForAndSeesSupportAsOfBuildTime() async throws {
        let seen = Recorder()
        let lost = LosingExecutor(seen: seen)
        let client = try BasecampClient(
            executor: lost, userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true))
        _ = try? await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(seen.all.count, 1, "no probe under an app executor")

        let recorder = Recorder()
        let advertising = try BasecampClient(
            executor: RecordingExecutor(seen: recorder), userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true))
        let projects = advertising.forAccount(account).projects
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        _ = try await projects.create(req: CreateProjectRequest(name: "b"))
        let requests = recorder.all
        XCTAssertFalse(requests[0].idempotent)
        XCTAssertEqual(requests[0].retryPolicy.maxAttempts, 1)
        XCTAssertTrue(requests[1].idempotent, "built after an answer advertised")
        XCTAssertGreaterThan(requests[1].retryPolicy.maxAttempts, 1)
    }

    func testAWrappedDefaultExecutorNeverProbes() async throws {
        let transport = MockTransport { _ in throw URLError(.networkConnectionLost) }
        let inner = DefaultExecutor(accessToken: "t", userAgent: "t", config: BasecampConfig(enableRetry: true), transport: transport)
        let client = try BasecampClient(
            executor: inner, userAgent: "t", config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true))
        _ = try? await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(transport.requests.count, 1)
    }

    // MARK: Refusals

    func testInProgressIsRetriedAfterRetryAfterAndAPlain409IsFinal() async throws {
        let transport = scripted([
            (200, ["Idempotency-Key-Honored": "?1"], project()),
            (409, ["Idempotency-Key-Honored": "?1", "Retry-After": "1"], refusal("idempotency_in_progress")),
            (201, [:], project()),
            (409, ["Idempotency-Key-Honored": "?1"], #"{"error": "Conflict"}"#),
        ])
        let client = makeTestClient(transport: transport, enableRetry: true)
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        let start = Date()
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(start), 0.9, "Retry-After was honoured")
        XCTAssertEqual(transport.requests.count, 3)
        do {
            _ = try await projects.create(req: CreateProjectRequest(name: "b"))
            XCTFail("the 409 succeeded")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 409)
        }
        XCTAssertEqual(transport.requests.count, 4)
    }

    func testTheOutcomeUnknownRefusalsCarryTheKeyTheRequestSent() async throws {
        for (status, code) in [(409, "idempotency_outcome_unknown"), (409, "idempotency_unreplayable"), (410, "idempotency_key_expired")] {
            let transport = scripted([(status, ["Idempotency-Key-Honored": "?1", "X-Request-Id": "r1"], refusal(code))])
            let client = makeTestClient(transport: transport, enableRetry: true)
            do {
                _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
                XCTFail("\(code) succeeded")
            } catch let error as OutcomeUnknownError {
                XCTAssertEqual(error.idempotencyKey, header(transport.requests[0], "Idempotency-Key"))
                XCTAssertTrue(isMinted(error.idempotencyKey))
                XCTAssertEqual(error.httpStatus, status)
                XCTAssertEqual(error.code, "outcome_unknown")
                XCTAssertFalse(error.isRetryable)
                XCTAssertEqual(error.exitCode, 7)
                XCTAssertEqual(error.requestId, "r1")
            }
            XCTAssertEqual(transport.requests.count, 1, "\(code) is never retried")
        }
        // The same status and code to a request with no key is any 409.
        let transport = scripted([(409, [:], refusal("idempotency_outcome_unknown"))])
        let client = makeTestClient(transport: transport)
        do {
            _ = try await client.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "c"))
            XCTFail("the 409 succeeded")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 409)
        }
    }

    func testARefusedMintedKeyIsResentOnceWithoutOne() async throws {
        let transport = scripted([
            (400, ["Idempotency-Key-Honored": "?1"], refusal("idempotency_unsupported")),
            (400, ["Idempotency-Key-Honored": "?1"], refusal("idempotency_unsupported")),
            (201, [:], project()),
        ])
        let client = makeTestClient(transport: transport, enableRetry: true)
        do {
            _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
            XCTFail("the second 400 succeeded")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 400, "the resend is never resent itself")
        }
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertTrue(isMinted(header(transport.requests[0], "Idempotency-Key")))
        XCTAssertNil(header(transport.requests[1], "Idempotency-Key"))
    }

    func testARefusedCallersKeyIsNotResent() async throws {
        let transport = scripted([(400, [:], refusal("idempotency_unsupported")), (201, [:], project())])
        let client = makeTestClient(transport: transport, enableRetry: true)
        do {
            _ = try await client.forAccount(account).projects.create(
                req: CreateProjectRequest(name: "a"), requestOptions: RequestOptions(headers: ["Idempotency-Key": "k"]))
            XCTFail("the 400 succeeded")
        } catch let error as BasecampError {
            guard case .validation = error else { return XCTFail("\(error) is not validation") }
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testAnAppExecutorGetsTheKeylessResendToo() async throws {
        let seen = Recorder()
        let client = try BasecampClient(
            executor: RefusingExecutor(seen: seen), userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(seen.all.count, 2)
        XCTAssertNotNil(seen.all[0].header("Idempotency-Key"))
        XCTAssertNil(seen.all[1].header("Idempotency-Key"))
        XCTAssertFalse(seen.all[1].idempotent)
        XCTAssertEqual(seen.all[1].retryPolicy.maxAttempts, 1)
    }
}

/// Loses every answer, recording what it was asked.
private struct LosingExecutor: RequestExecutor {
    let seen: Recorder
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        seen.add(request)
        throw URLError(.networkConnectionLost)
    }
}

/// Refuses a keyed request with 400 `idempotency_unsupported`, and creates an unkeyed one.
private struct RefusingExecutor: RequestExecutor {
    let seen: Recorder
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        seen.add(request)
        if request.header("Idempotency-Key") != nil {
            return ExecutorResponse(
                status: 400, headers: ["Content-Type": "application/json"],
                body: Data(#"{"error": "no", "code": "idempotency_unsupported"}"#.utf8), url: request.url)
        }
        return ExecutorResponse(
            status: 201, headers: ["Content-Type": "application/json"], body: Data(project().utf8), url: request.url)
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

/// SPEC §13 "Capture", "Support, per origin": a response another origin
/// answered (here a redirect the transport followed off the API origin) is
/// neither captured, judged nor read for key support.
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

    func testAForeignAnswersTokenIsNotCaptured() async throws {
        let client = makeTestClient(transport: foreign(200, ["Fresh-After": "v1.foreign"], project()))
        try client.freshAfter.absorb("v1.mine")
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.mine"])
    }

    func testAForeignAnswerSaysNothingAboutSupport() async throws {
        let client = makeTestClient(transport: foreign(201, ["Idempotency-Key-Honored": "?1"], project()), enableRetry: true)
        _ = try await client.forAccount(account).projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(client.httpClient.idempotencySupport.state, .unknown, "neither its ?1 nor its 2xx counts")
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
        XCTAssertEqual(client.httpClient.idempotencySupport.state, .honoured)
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

    func testAnUnrecognisedFreshnessOnA304DropsNothing() async throws {
        let (client, transport) = client(["Freshness": "invalid"])
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.old"])
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(header(transport.requests[1], "Fresh-After"), "v1.old")
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.old"])
    }

    func testA304sTokenIsCaptured() async throws {
        let (client, _) = client(["Fresh-After": "v1.new"])
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.old", "v1.new"])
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
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.old", "v1.new"])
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

/// Holds a client a transport closure reaches before the client exists.
private final class ClientBox: @unchecked Sendable {
    var client: BasecampClient?
}

/// Round-3 review threads on PR #1308: each test fails without its fix.
final class WriteConsistencyRoundThreeTests: XCTestCase {
    private let refusal = { (code: String) in #"{"error": "Idempotency refusal", "code": "\#(code)"}"# }
    private let onlyIfCached = RequestOptions(headers: ["Cache-Control": "only-if-cached"])

    private func status(_ client: BasecampClient) -> IdempotencySupport.State {
        client.httpClient.idempotencySupport.state
    }

    // T6/T25: a keyed create reads support at each retry, not as built.
    func testAKeyedCreateStopsRetryingOnceSupportIsWithdrawnInFlight() async throws {
        let box = ClientBox()
        let transport = MockTransport { request in
            if request.httpMethod == "POST" {
                // Another response, mid-call, withdraws support.
                box.client?.httpClient.idempotencySupport.observe(status: 200, honoredHeader: nil)
                throw URLError(.networkConnectionLost)
            }
            return (Data(project().utf8), HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "Idempotency-Key-Honored": "?1"])!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        box.client = client
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(status(client), .honoured)
        _ = try? await projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(status(client), .notHonoured)
        XCTAssertEqual(transport.requests.map { $0.request.httpMethod }, ["GET", "POST"],
                       "the lost create is not resent once support is withdrawn")
    }

    // T15: a wrapped DefaultExecutor retries an honoured create's in-progress 409.
    func testAWrappedDefaultExecutorRetriesAnInProgress409() async throws {
        let transport = scripted([
            (200, ["Idempotency-Key-Honored": "?1"], project()),
            (409, ["Idempotency-Key-Honored": "?1", "Retry-After": "0"], refusal("idempotency_in_progress")),
            (201, ["Idempotency-Key-Honored": "?1"], project()),
        ])
        let inner = DefaultExecutor(accessToken: "t", userAgent: "t", config: BasecampConfig(enableRetry: true), transport: transport)
        let client = try BasecampClient(
            executor: inner, userAgent: "t", config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true))
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        XCTAssertEqual(transport.requests.count, 3, "the in-progress 409 was retried")
        XCTAssertNotNil(header(transport.requests[1], "Idempotency-Key"))
        XCTAssertEqual(header(transport.requests[1], "Idempotency-Key"), header(transport.requests[2], "Idempotency-Key"))
    }

    // T14: a token a failed attempt earned survives a retry whose answer carries none.
    func testEachAttemptsTokenIsCaptured() async throws {
        let transport = scripted([(503, ["Fresh-After": "v1.attempt", "Retry-After": "0"], "{}"), (200, [:], project())])
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try await client.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "c"))
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.attempt"])
    }

    // A download's hop 1 reads the jar again for its retry, as any read does.
    func testADownloadsRetryCarriesTheTokenItsFirstAttemptEarned() async throws {
        let transport = scripted([(503, ["Fresh-After": "v1.attempt", "Retry-After": "0"], "{}"), (200, [:], "file")])
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try await client.forAccount(account).downloadURL("\(api)/attachments/abc/download/report.pdf")
        XCTAssertEqual(transport.requests.map { header($0, "Fresh-After") }, [nil, "v1.attempt"])
        XCTAssertEqual(transport.requests.map { header($0, "Cache-Control") }, [nil, "no-cache"])
    }

    // What the caller set stays the caller's on a retry.
    func testARetryLeavesTheCallersHeadersAlone() async throws {
        let transport = scripted([(503, ["Fresh-After": "v1.attempt", "Retry-After": "0"], "{}"), (200, [:], project())])
        let client = makeTestClient(transport: transport, enableRetry: true)
        let options = RequestOptions(headers: ["cache-control": "max-age=5", "fresh-after": "v1.mine"])
        _ = try await client.forAccount(account).projects.get(projectId: 1, requestOptions: options)
        XCTAssertEqual(transport.requests.map { header($0, "Fresh-After") }, ["v1.mine", "v1.mine"])
        XCTAssertEqual(transport.requests.map { header($0, "Cache-Control") }, ["max-age=5", "max-age=5"])
    }

    // A wrapped DefaultExecutor has a jar of its own: it sends what it was handed.
    func testAWrappedDefaultExecutorsRetryKeepsTheTokensItWasHanded() async throws {
        let transport = scripted([(503, ["Retry-After": "0"], "{}"), (200, [:], project())])
        let client = try BasecampClient(
            executor: DefaultExecutor(accessToken: "t", userAgent: "test", transport: transport), userAgent: "test")
        client.freshAfter.capture("v1.w")
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(transport.requests.map { header($0, "Fresh-After") }, ["v1.w", "v1.w"])
    }

    func testAFailedAttemptsTokenOffTheAPIOriginIsNotCaptured() async throws {
        let transport = MockTransport { _ in
            (Data("{}".utf8), HTTPURLResponse(
                url: URL(string: "https://storage.example.com/x")!, statusCode: 503, httpVersion: "HTTP/1.1",
                headerFields: ["Fresh-After": "v1.foreign", "Retry-After": "0"])!)
        }
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try? await client.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "c"))
        XCTAssertGreaterThan(transport.requests.count, 1)
        XCTAssertEqual(client.freshAfter.tokens(), [])
    }

    // T27: the caller's own only-if-cached is cache-only for require, and so is configure's.
    func testACallersOnlyIfCachedIsCacheOnly() async throws {
        let transport = scripted([(200, ["Freshness": "fresh", "Fresh-After": "v1.cached"], project())])
        let client = makeTestClient(transport: transport)
        let projects = client.forAccount(account).projects
        do {
            _ = try await projects.get(projectId: 1, requestOptions: onlyIfCached.with(FreshnessMode.Key.self, .require))
            XCTFail("a cache-only read confirmed a write")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error.freshness, .unknown)
        }
        XCTAssertEqual(client.freshAfter.tokens(), [], "a cache-only answer captures nothing")

    }

    // A configure hook's only-if-cached is cache-only as surely as the
    // caller's: the transport stub plays the cache beneath, answering with a
    // stored response that carries a token, Freshness: fresh and ?1.
    func testConfiguresOnlyIfCachedIsCacheOnlyForTheJarSupportAndRequire() async throws {
        let stored: [String: String] = [
            "Fresh-After": "v1.stored", "Freshness": "fresh", "Idempotency-Key-Honored": "?1",
        ]
        let transport = scripted([(200, stored, project())])
        let client = makeTestClient(transport: transport)
        try client.freshAfter.absorb("v1.mine")
        let configured = RequestOptions(configure: { $0.setValue("only-if-cached", forHTTPHeaderField: "Cache-Control") })
        do {
            _ = try await client.forAccount(account).projects.get(
                projectId: 1, requestOptions: configured.with(FreshnessMode.Key.self, .require))
            XCTFail("a cache-only read confirmed a write")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error, NotConfirmedError(freshness: .unknown, httpStatus: 200))
        }
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(header(transport.requests[0], "Cache-Control"), "only-if-cached")
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.mine"], "the jar is unchanged")
        XCTAssertEqual(status(client), .unknown, "support is unchanged")

        // A walk's follow-up page judges its own request as sent too.
        let next = "<\(api)/projects.json?page=2>; rel=\"next\""
        let walk = scripted([(200, ["Freshness": "fresh", "Link": next], "[\(project(1))]"), (200, stored, "[\(project(2))]")])
        let walking = makeTestClient(transport: walk)
        let secondPage = RequestOptions(configure: { request in
            if request.url?.query?.contains("page=2") == true {
                request.setValue("only-if-cached", forHTTPHeaderField: "Cache-Control")
            }
        })
        do {
            _ = try await walking.forAccount(account).projects.list(
                requestOptions: secondPage.with(FreshnessMode.Key.self, .require))
            XCTFail("a cache-only page confirmed a write")
        } catch let error as NotConfirmedError {
            XCTAssertEqual(error.freshness, .unknown)
        }
        XCTAssertEqual(walk.requests.count, 2)
        XCTAssertEqual(walking.freshAfter.tokens(), [])
        XCTAssertEqual(status(walking), .notHonoured, "page 1's 2xx withdrew it; page 2's stored ?1 set nothing")
    }

    // T30: a cache-only answer neither sets nor withdraws key support.
    func testACacheOnlyAnswerSaysNothingOfKeySupport() async throws {
        let advertising = makeTestClient(transport: scripted([(200, ["Idempotency-Key-Honored": "?1"], project())]))
        _ = try await advertising.forAccount(account).projects.get(projectId: 1, requestOptions: onlyIfCached)
        XCTAssertEqual(status(advertising), .unknown, "a stored ?1 does not set support")

        let silent = makeTestClient(transport: scripted([
            (200, ["Idempotency-Key-Honored": "?1"], project()), (200, [:], project()),
        ]))
        _ = try await silent.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(status(silent), .honoured)
        _ = try await silent.forAccount(account).projects.get(projectId: 1, requestOptions: onlyIfCached)
        XCTAssertEqual(status(silent), .honoured, "a stored 2xx without the header does not withdraw it")

        let configured = makeTestClient(transport: scripted([(200, ["Idempotency-Key-Honored": "?1"], project())]))
        _ = try await configured.forAccount(account).projects.get(
            projectId: 1, requestOptions: RequestOptions(configure: { $0.setValue("only-if-cached", forHTTPHeaderField: "Cache-Control") }))
        XCTAssertEqual(status(configured), .unknown, "configure's only-if-cached is answered by a cache beneath too")
    }

    func testAnAppExecutorsCacheOnlyAnswerSaysNothingOfKeySupport() async throws {
        let seen = Recorder()
        let client = try BasecampClient(
            executor: RecordingExecutor(seen: seen), userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        _ = try? await client.forAccount(account).projects.get(
            projectId: 1, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        _ = try? await client.forAccount(account).projects.get(projectId: 1, requestOptions: onlyIfCached)
        XCTAssertEqual(seen.all.count, 2)
        XCTAssertEqual(status(client), .unknown)
    }

    // SPEC §13 "The key is the SDK's, not configure's": a hook that adds,
    // removes or changes the Idempotency-Key is refused with usage before
    // that request is sent, on every attempt.

    private func assertKeyRefusal(
        _ body: () async throws -> Void, _ label: String, file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            try await body()
            XCTFail("\(label): the configured request went out", file: file, line: line)
        } catch BasecampError.usage(let message, _) {
            XCTAssertTrue(message.contains("Idempotency-Key"), "\(label): \(message)", file: file, line: line)
        } catch {
            XCTFail("\(label): expected usage, got \(error)", file: file, line: line)
        }
    }

    private func honouredClient(_ transport: MockTransport) async throws -> BasecampClient {
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(status(client), .honoured, "a 503 or lost response would retry on this origin")
        return client
    }

    private func posts(_ transport: MockTransport) -> [MockTransport.RecordedRequest] {
        transport.requests.filter { $0.request.httpMethod == "POST" }
    }

    // (a) and (b): attempt 1's hook removes or replaces the key: nothing sent.
    func testConfigureRemovingOrReplacingTheKeyIsRefusedBeforeAnyPOST() async throws {
        for (label, value) in [("removes", nil as String?), ("replaces", "other")] {
            let transport = scripted([(200, ["Idempotency-Key-Honored": "?1"], project()), (201, [:], project())])
            let client = try await honouredClient(transport)
            let hook = RequestOptions(configure: { $0.setValue(value, forHTTPHeaderField: "Idempotency-Key") })
            await assertKeyRefusal({
                _ = try await client.forAccount(account).projects.create(
                    req: CreateProjectRequest(name: "a"), requestOptions: hook)
            }, label)
            XCTAssertEqual(posts(transport).count, 0, "\(label): no POST reached the transport")
        }
    }

    // (c): a hook that adds a key to a request that carried none.
    func testConfigureAddingAKeyIsRefused() async throws {
        let transport = scripted([(200, [:], project())])
        let client = makeTestClient(transport: transport, enableRetry: true)
        let adding = RequestOptions(configure: { $0.setValue("added", forHTTPHeaderField: "Idempotency-Key") })
        await assertKeyRefusal({
            _ = try await client.forAccount(account).projects.get(projectId: 1, requestOptions: adding)
        }, "GET")
        XCTAssertEqual(transport.requests.count, 0, "the GET was not sent")

        // The keyless resend after a 400 idempotency_unsupported to the
        // minted key carries no key; a hook that adds one there is refused.
        let refusing = scripted([(400, [:], refusal("idempotency_unsupported")), (201, [:], project())])
        let resending = makeTestClient(transport: refusing, enableRetry: true)
        let counter = AttemptCounter()
        let onResend = RequestOptions(configure: { request in
            if counter.next() > 1 { request.setValue("added", forHTTPHeaderField: "Idempotency-Key") }
        })
        await assertKeyRefusal({
            _ = try await resending.forAccount(account).projects.create(
                req: CreateProjectRequest(name: "a"), requestOptions: onResend)
        }, "keyless resend")
        XCTAssertEqual(counter.next(), 3, "configure ran on the resend")
        XCTAssertEqual(posts(refusing).count, 1, "only the keyed POST was sent")
        XCTAssertNotNil(header(posts(refusing)[0], "Idempotency-Key"))
    }

    // (d): attempt 1 keeps the key; attempt 2 (after a 503 on an honoured
    // origin) changes or removes it: one POST on the wire, usage error.
    func testARetryWhoseConfigureTouchesTheKeyEndsTheCallWithUsage() async throws {
        for (label, attempt2Key) in [("changes", "changed"), ("removes", nil as String?)] {
            let transport = scripted([
                (200, ["Idempotency-Key-Honored": "?1"], project()),
                (503, ["Retry-After": "0"], "{}"),
                (201, [:], project()),
            ])
            let client = try await honouredClient(transport)
            let counter = AttemptCounter()
            let hook = RequestOptions(configure: { request in
                if counter.next() > 1 { request.setValue(attempt2Key, forHTTPHeaderField: "Idempotency-Key") }
            })
            await assertKeyRefusal({
                _ = try await client.forAccount(account).projects.create(
                    req: CreateProjectRequest(name: "a"), requestOptions: hook)
            }, label)
            XCTAssertEqual(counter.next(), 3, "\(label): configure ran on attempt 2 and nothing after")
            XCTAssertEqual(posts(transport).count, 1, "\(label): exactly one POST reached the transport")
            XCTAssertNotNil(header(posts(transport)[0], "Idempotency-Key"), "\(label): attempt 1 carried the SDK's key")
        }
    }

    // A keyed POST handed to `retrying()` over a DefaultExecutor, as an app
    // that builds its own request does.
    private func keyedPOST(_ options: RequestOptions) -> ExecutorRequest {
        ExecutorRequest(
            operation: OperationInfo(service: "Projects", operation: "CreateProject", resourceType: "project",
                                     isMutation: true, projectId: nil, resourceId: nil),
            method: "POST", url: URL(string: "\(api)/projects.json")!,
            headers: ["Idempotency-Key": "k1", "Content-Type": "application/json"],
            idempotent: true, requestOptions: options,
            retryPolicy: RetryConfig(maxAttempts: 3, baseDelayMs: 1, backoff: .constant, retryOn: [503]))
    }

    private func wrappedDefault(_ transport: MockTransport) -> any RequestExecutor {
        DefaultExecutor(
            accessToken: "t", userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true), transport: transport
        ).retrying()
    }

    // (a) through a wrapped DefaultExecutor.
    func testAWrappedDefaultExecutorRefusesAHookThatRemovesTheKey() async throws {
        let transport = scripted([(201, [:], project())])
        let removing = RequestOptions(configure: { $0.setValue(nil, forHTTPHeaderField: "Idempotency-Key") })
        await assertKeyRefusal({ _ = try await self.wrappedDefault(transport).execute(self.keyedPOST(removing)) },
                               "wrapped, removes")
        XCTAssertEqual(transport.requests.count, 0)
    }

    // (d) through a wrapped DefaultExecutor: its outer loop resends the 503,
    // and the resend's hook changes the key.
    func testAWrappedDefaultExecutorEndsARetryWhoseHookChangesTheKey() async throws {
        let transport = scripted([(503, ["Retry-After": "0"], "{}"), (201, [:], project())])
        let counter = AttemptCounter()
        let hook = RequestOptions(configure: { request in
            if counter.next() > 1 { request.setValue("changed", forHTTPHeaderField: "Idempotency-Key") }
        })
        await assertKeyRefusal({ _ = try await self.wrappedDefault(transport).execute(self.keyedPOST(hook)) },
                               "wrapped, changes on attempt 2")
        XCTAssertEqual(counter.next(), 3, "configure ran on attempt 2 and nothing after")
        XCTAssertEqual(transport.requests.count, 1, "exactly one POST reached the transport")
        XCTAssertEqual(header(transport.requests[0], "Idempotency-Key"), "k1")
    }

    // retrying() over a DefaultExecutor resends a keyed POST's in-progress
    // 409 like a 503: same key, Retry-After honoured.
    func testRetryingOverADefaultExecutorResendsAnInProgress409() async throws {
        let transport = scripted([
            (200, ["Idempotency-Key-Honored": "?1"], project()),
            (409, ["Idempotency-Key-Honored": "?1", "Retry-After": "0"], refusal("idempotency_in_progress")),
            (201, ["Idempotency-Key-Honored": "?1"], project()),
        ])
        let client = try BasecampClient(
            executor: wrappedDefault(transport), userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true))
        let projects = client.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        _ = try await projects.create(req: CreateProjectRequest(name: "a"))
        let sent = posts(transport)
        XCTAssertEqual(sent.count, 2, "the in-progress 409 was resent")
        XCTAssertNotNil(header(sent[0], "Idempotency-Key"))
        XCTAssertEqual(header(sent[0], "Idempotency-Key"), header(sent[1], "Idempotency-Key"))
    }
}

private final class AttemptCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    func next() -> Int { lock.withLock { count += 1; return count } }
}

/// Captures a newer write's token after the stack beneath captured a
/// response's and before the call settles it: what a write landing in
/// between does.
private struct NewerWriteBetweenCaptures: BasecampHooks {
    let box: ClientBox
    let token: String
    func onRequestEnd(_ info: RequestInfo, result: RequestResult) {
        box.client?.freshAfter.capture(token)
    }
}

/// Round-6 review threads on PR #1308: each test fails without its fix.
final class WriteConsistencyRoundSixTests: XCTestCase {
    private let onlyIfCached = RequestOptions(headers: ["cache-control": "max-age=0, Only-If-Cached"])

    // Class C: a caller's Cache-Control: only-if-cached is a cache-only read,
    // so it carries no Fresh-After (SPEC §13 "Attach"), on the default stack...
    func testACallersOnlyIfCachedReadCarriesNoFreshAfter() async throws {
        let transport = scripted([(200, ["Fresh-After": "v1.w"], project()), (200, [:], project())])
        let client = makeTestClient(transport: transport)
        let projects = client.forAccount(account).projects
        _ = try await projects.update(projectId: 1, req: UpdateProjectRequest(name: "x"))
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.w"])
        _ = try await projects.get(projectId: 1, requestOptions: onlyIfCached)
        let read = transport.requests[1]
        XCTAssertNil(header(read, "Fresh-After"), "a cache-only read carries no token")
        XCTAssertEqual(header(read, "Cache-Control"), "max-age=0, Only-If-Cached")

        // ...on a follow-up page as built...
        let page = try client.httpClient.makeRequest(
            OperationInfo(service: "T", operation: "T", resourceType: "t", isMutation: false),
            method: "GET", url: "\(api)/projects.json?page=2", body: nil, idempotent: true,
            requestOptions: onlyIfCached, kind: .page)
        XCTAssertNil(page.header("Fresh-After"))
    }

    // ...and as handed to an app executor.
    func testAnAppExecutorsCallerOnlyIfCachedReadCarriesNoFreshAfter() async throws {
        let seen = Recorder()
        let client = try BasecampClient(
            executor: RecordingExecutor(seen: seen), userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        try client.freshAfter.absorb("v1.w")
        _ = try? await client.forAccount(account).projects.get(projectId: 1, requestOptions: onlyIfCached)
        _ = try? await client.forAccount(account).projects.get(projectId: 1)
        XCTAssertEqual(seen.all.count, 2)
        XCTAssertNil(seen.all[0].header("Fresh-After"), "the cache-only read carries no token")
        XCTAssertEqual(seen.all[1].header("Fresh-After"), "v1.w", "a plain read still does")
    }

    // Each response is captured once: the stack beneath captured the write's
    // token, a newer write's token arrived, and settlement must not capture
    // the older one again, moving it past the newer one.
    func testAResponseCapturedBeneathIsNotCapturedAgainOnSettlement() async throws {
        let box = ClientBox()
        let transport = scripted([(200, ["Fresh-After": "v1.older"], project())])
        let client = makeTestClient(
            transport: transport, hooks: NewerWriteBetweenCaptures(box: box, token: "v1.newer"))
        box.client = client
        _ = try await client.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "x"))
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.older", "v1.newer"])
    }

    // The same on a download's hop 1, which the stack beneath captures per attempt too.
    func testADownloadsHopOneIsCapturedOnce() async throws {
        let box = ClientBox()
        let transport = MockTransport { request in
            (Data("file".utf8), HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/pdf", "Fresh-After": "v1.older"])!)
        }
        let client = makeTestClient(
            transport: transport, hooks: NewerWriteBetweenCaptures(box: box, token: "v1.newer"))
        box.client = client
        _ = try await client.forAccount(account).downloadURL("\(api)/attachments/abc/download/report.pdf")
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.older", "v1.newer"])
    }

    // A follow-up page has no capture beneath it: settlement is its one
    // capture, so each page's token still lands, in order.
    func testEachPageOfAWalkIsStillCaptured() async throws {
        let next = "<\(api)/projects.json?page=2>; rel=\"next\""
        let transport = scripted([
            (200, ["Fresh-After": "v1.page1", "Link": next], "[\(project(1))]"),
            (200, ["Fresh-After": "v1.page2"], "[\(project(2))]"),
        ])
        let client = makeTestClient(transport: transport)
        _ = try await client.forAccount(account).projects.list()
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.page1", "v1.page2"])
    }

    // An app executor's answer is captured once, at settlement: there is no
    // capture beneath it.
    func testAnAppExecutorsAnswerIsStillCaptured() async throws {
        struct Tokened: RequestExecutor {
            func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
                ExecutorResponse(
                    status: 200, headers: ["Content-Type": "application/json", "Fresh-After": "v1.app"],
                    body: Data(project().utf8), url: request.url)
            }
        }
        let client = try BasecampClient(
            executor: Tokened(), userAgent: "t", config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        _ = try await client.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "x"))
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.app"])
    }
}

/// Starts one call on another client from inside a hook, as an app's hook
/// may: the Task it starts inherits the hook's task-locals.
private final class SpawnOnce: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Void, Never>?
    private let onStart: Bool
    private let call: @Sendable () async -> Void
    init(onStart: Bool, _ call: @escaping @Sendable () async -> Void) {
        self.onStart = onStart
        self.call = call
    }
    private func spawn() {
        lock.withLock {
            if task == nil { task = Task { await call() } }
        }
    }
    func onRequestStart(_ info: RequestInfo) { if onStart { spawn() } }
    func onRequestEnd(_ info: RequestInfo, result: RequestResult) { if !onStart { spawn() } }
    func wait() async { await lock.withLock { task }?.value }
}

/// Answers every request 200 with a project and a token, as an app's executor.
private struct TokenedExecutor: RequestExecutor {
    let token: String
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        ExecutorResponse(
            status: 200, headers: ["Content-Type": "application/json", "Fresh-After": token],
            body: Data(project().utf8), url: request.url)
    }
}

/// Round-7 review threads on PR #1308: each test fails without its fix.
final class WriteConsistencyRoundSevenTests: XCTestCase {
    private func tokened(_ token: String) -> MockTransport {
        scripted([(200, ["Fresh-After": token], project())])
    }

    // Class E: a call started from another call's hook settles on a record
    // of its own, not the one it inherited, already marked captured.
    func testACallStartedFromAHookCapturesItsOwnToken() async throws {
        let inner = try BasecampClient(
            executor: TokenedExecutor(token: "v1.inner"), userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        let spawn = SpawnOnce(onStart: false) {
            _ = try? await inner.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "i"))
        }
        let outer = makeTestClient(transport: tokened("v1.outer"), hooks: spawn)
        _ = try await outer.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "o"))
        await spawn.wait()
        XCTAssertEqual(outer.freshAfter.tokens(), ["v1.outer"])
        XCTAssertEqual(inner.freshAfter.tokens(), ["v1.inner"], "the inner call's token is captured")
    }

    // Class E: a wrapped DefaultExecutor's client captures into its own jar;
    // that is no capture of the outer client's call, whose settlement still
    // captures into the outer jar.
    func testAWrappedDefaultExecutorStartedFromAHookLeavesTheOuterCaptureToSettlement() async throws {
        let wrapped = try BasecampClient(
            executor: DefaultExecutor(accessToken: "t", userAgent: "t", transport: tokened("v1.wrapped")),
            userAgent: "t", config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        let spawn = SpawnOnce(onStart: true) {
            _ = try? await wrapped.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "w"))
        }
        let outer = makeTestClient(transport: tokened("v1.outer"), hooks: spawn)
        _ = try await outer.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "o"))
        await spawn.wait()
        XCTAssertEqual(wrapped.freshAfter.tokens(), ["v1.wrapped"], "the wrapping client's jar gets the token")
    }

    // Class E: nothing beneath an app executor writes to a record it did
    // not install: an enclosing call's record is left as it was.
    func testAnAppExecutorsCallLeavesAnEnclosingRecordAlone() async throws {
        let wrapped = try BasecampClient(
            executor: DefaultExecutor(accessToken: "t", userAgent: "t", transport: tokened("v1.wrapped")),
            userAgent: "t", config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        let enclosing = SentRequest()
        try await SentRequest.$current.withValue(enclosing) {
            _ = try await wrapped.forAccount(account).projects.update(projectId: 1, req: UpdateProjectRequest(name: "w"))
            _ = try await wrapped.forAccount(account).projects.get(
                projectId: 1, requestOptions: RequestOptions(headers: ["Cache-Control": "only-if-cached"]))
        }
        XCTAssertFalse(enclosing.wasCaptured, "the wrapped stack marked the enclosing record captured")
        XCTAssertFalse(enclosing.wasCacheOnly, "the wrapped stack wrote its cache-only onto the enclosing record")
        XCTAssertEqual(wrapped.freshAfter.tokens(), ["v1.wrapped"])
    }

    // Class E: a DefaultExecutor an app calls directly, from a Task that
    // inherited a call's record, leaves that record alone too.
    func testADefaultExecutorCalledDirectlyLeavesAnEnclosingRecordAlone() async throws {
        let executor = DefaultExecutor(
            accessToken: "t", userAgent: "t", config: BasecampConfig(baseURL: "https://3.basecampapi.com"),
            transport: tokened("v1.direct"))
        let put = ExecutorRequest(
            operation: OperationInfo(service: "Projects", operation: "UpdateProject", resourceType: "project",
                                     isMutation: true, projectId: 1, resourceId: nil),
            method: "PUT", url: URL(string: "\(api)/projects/1.json")!,
            headers: ["Content-Type": "application/json"], idempotent: true,
            retryPolicy: RetryConfig(maxAttempts: 1, baseDelayMs: 1, backoff: .constant, retryOn: []))
        let enclosing = SentRequest()
        _ = try await SentRequest.$current.withValue(enclosing) { try await executor.execute(put) }
        XCTAssertFalse(enclosing.wasCaptured, "the executor's stack marked the enclosing record captured")
    }
}

/// Answers every request with the status and headers it was built with, as an app's executor.
private struct AnsweringExecutor: RequestExecutor {
    let status: Int
    let headers: [String: String]
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        ExecutorResponse(
            status: status, headers: headers.merging(["Content-Type": "application/json"]) { a, _ in a },
            body: Data(project().utf8), url: request.url)
    }
}

/// Round-7 class A: only a GET or HEAD can be cache-only. A write carrying a
/// caller's only-if-cached is still answered by the origin, so its token is
/// captured and its answer read for key support, on every path.
final class WriteConsistencyRoundSevenCacheOnlyWriteTests: XCTestCase {
    private let onlyIfCached = RequestOptions(headers: ["Cache-Control": "only-if-cached"])

    private func status(_ client: BasecampClient) -> IdempotencySupport.State {
        client.httpClient.idempotencySupport.state
    }

    func testAWriteCarryingOnlyIfCachedCapturesEachAttemptsToken() async throws {
        let transport = scripted([(503, ["Fresh-After": "v1.attempt", "Retry-After": "0"], "{}"), (200, [:], project())])
        let client = makeTestClient(transport: transport, enableRetry: true)
        _ = try await client.forAccount(account).projects.update(
            projectId: 1, req: UpdateProjectRequest(name: "c"), requestOptions: onlyIfCached)
        XCTAssertEqual(transport.requests.map { header($0, "Cache-Control") }, ["only-if-cached", "only-if-cached"],
                       "the caller's header goes out as given")
        XCTAssertEqual(client.freshAfter.tokens(), ["v1.attempt"])

        let single = makeTestClient(transport: scripted([(200, ["Fresh-After": "v1.w"], project())]))
        _ = try await single.forAccount(account).projects.update(
            projectId: 1, req: UpdateProjectRequest(name: "c"), requestOptions: onlyIfCached)
        XCTAssertEqual(single.freshAfter.tokens(), ["v1.w"])
    }

    func testACreateCarryingOnlyIfCachedIsReadForKeySupport() async throws {
        let withdrawing = makeTestClient(transport: scripted([
            (200, ["Idempotency-Key-Honored": "?1"], project()), (201, [:], project()),
        ]))
        let projects = withdrawing.forAccount(account).projects
        _ = try await projects.get(projectId: 1)
        XCTAssertEqual(status(withdrawing), .honoured)
        _ = try await projects.create(req: CreateProjectRequest(name: "a"), requestOptions: onlyIfCached)
        XCTAssertEqual(status(withdrawing), .notHonoured, "the create's 2xx without the header withdraws support")

        let setting = makeTestClient(transport: scripted([
            (201, ["Idempotency-Key-Honored": "?1", "Fresh-After": "v1.created"], project()),
        ]))
        _ = try await setting.forAccount(account).projects.create(
            req: CreateProjectRequest(name: "a"), requestOptions: onlyIfCached)
        XCTAssertEqual(status(setting), .honoured, "the create's ?1 sets support")
        XCTAssertEqual(setting.freshAfter.tokens(), ["v1.created"])
    }

    func testAnAppExecutorsWriteCarryingOnlyIfCachedIsCapturedAndReadForKeySupport() async throws {
        let config = BasecampConfig(baseURL: "https://3.basecampapi.com")
        let tokened = try BasecampClient(
            executor: AnsweringExecutor(status: 200, headers: ["Fresh-After": "v1.app"]), userAgent: "t", config: config)
        _ = try await tokened.forAccount(account).projects.update(
            projectId: 1, req: UpdateProjectRequest(name: "c"), requestOptions: onlyIfCached)
        XCTAssertEqual(tokened.freshAfter.tokens(), ["v1.app"])

        let setting = try BasecampClient(
            executor: AnsweringExecutor(status: 201, headers: ["Idempotency-Key-Honored": "?1", "Fresh-After": "v1.created"]),
            userAgent: "t", config: config)
        _ = try await setting.forAccount(account).projects.create(
            req: CreateProjectRequest(name: "a"), requestOptions: onlyIfCached)
        XCTAssertEqual(status(setting), .honoured)
        XCTAssertEqual(setting.freshAfter.tokens(), ["v1.created"])

        let withdrawing = try BasecampClient(
            executor: AnsweringExecutor(status: 201, headers: [:]), userAgent: "t", config: config)
        withdrawing.httpClient.idempotencySupport.observe(status: 200, honoredHeader: "?1")
        _ = try await withdrawing.forAccount(account).projects.create(
            req: CreateProjectRequest(name: "a"), requestOptions: onlyIfCached)
        XCTAssertEqual(status(withdrawing), .notHonoured)

        // A wrapped DefaultExecutor: the wrapping client settles and captures.
        let wrapped = try BasecampClient(
            executor: DefaultExecutor(
                accessToken: "t", userAgent: "t",
                transport: scripted([(200, ["Fresh-After": "v1.wrapped"], project())])),
            userAgent: "t", config: config)
        _ = try await wrapped.forAccount(account).projects.update(
            projectId: 1, req: UpdateProjectRequest(name: "c"), requestOptions: onlyIfCached)
        XCTAssertEqual(wrapped.freshAfter.tokens(), ["v1.wrapped"])
    }
}
