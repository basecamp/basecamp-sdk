import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §14 "Temporary Download URL Handoff": `resolveDownloadURL` stops at
/// hop 1's redirect.
final class ResolveDownloadTests: XCTestCase {
    private static let api = "https://3.basecampapi.com"
    private static let source =
        "https://storage.3.basecamp.com/999999999/blobs/k/download/my%20video.mp4?attachment=true"
    private static let signed = "https://storage.example.com/bucket/file?signature=S1GNED"

    private static func redirect(
        _ location: String?, status: Int = 302, from request: URLRequest
    ) -> (Data, URLResponse) {
        (Data(), makeHTTPResponse(
            url: request.url!.absoluteString, statusCode: status,
            headers: location.map { ["Location": $0] } ?? [:]))
    }

    private func failure(_ call: () async throws -> DownloadLocation) async -> BasecampError? {
        do {
            _ = try await call()
            return nil
        } catch {
            return error as? BasecampError
        }
    }

    func testAnswersTheAuthorizedAddressAndNeverContactsStorage() async throws {
        let transport = MockTransport { Self.redirect(Self.signed, from: $0) }
        let location = try await makeTestAccountClient(transport: transport).resolveDownloadURL(Self.source)

        XCTAssertEqual(location.url.absoluteString, Self.signed)
        XCTAssertEqual(location.filename, "my video.mp4")
        XCTAssertEqual(transport.requests.count, 1)
        let sent = try XCTUnwrap(transport.lastRequest)
        XCTAssertEqual(
            sent.request.url?.absoluteString,
            "\(Self.api)/999999999/blobs/k/download/my%20video.mp4?attachment=true")
        XCTAssertEqual(sent.request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
        XCTAssertFalse(sent.followsRedirects)
    }

    /// Encoded separators reach the API as the caller's URL spells them.
    func testHopOneKeepsTheURLsOwnEncoding() async throws {
        let transport = MockTransport { Self.redirect(Self.signed, from: $0) }
        let encoded = "/999999999/blobs/k/download/a%2Fb.mp4?name=x%26y%2Bz&a=b+c"
        _ = try await makeTestAccountClient(transport: transport)
            .resolveDownloadURL("https://storage.3.basecamp.com\(encoded)")
        XCTAssertEqual(transport.lastRequest?.request.url?.absoluteString, "\(Self.api)\(encoded)")
    }

    func testAnAddressRendersRedacted() {
        let location = DownloadLocation(url: URL(string: Self.signed)!, filename: "video.mp4")
        var dumped = ""
        dump(location, to: &dumped)
        for rendering in ["\(location)", String(reflecting: location), "\(Optional(location) as Any)", dumped] {
            XCTAssertTrue(rendering.contains("[REDACTED]"), rendering)
            XCTAssertTrue(rendering.contains("video.mp4"), rendering)
            XCTAssertFalse(rendering.contains("storage.example.com"), rendering)
        }
    }

    func testAcceptsOnlyAnAddressSafeToHandOut() async throws {
        let local = "http://localhost:3000"
        let cases: [(name: String, base: String, location: String?, status: Int, resolved: String?)] = [
            ("301", Self.api, Self.signed, 301, Self.signed),
            ("302", Self.api, Self.signed, 302, Self.signed),
            ("303", Self.api, Self.signed, 303, Self.signed),
            ("307", Self.api, Self.signed, 307, Self.signed),
            ("308", Self.api, Self.signed, 308, Self.signed),
            ("relative", Self.api, "/signed/file?s=S1GNED", 302, "\(Self.api)/signed/file?s=S1GNED"),
            ("local HTTP", local, "http://127.0.0.1/f?s=S1GNED", 302, "http://127.0.0.1/f?s=S1GNED"),
            ("development host", local, "http://storage.test/f?s=S1GNED", 302, "http://storage.test/f?s=S1GNED"),
            ("missing", Self.api, nil, 302, nil),
            ("empty", Self.api, "", 302, nil),
            ("malformed", Self.api, "https://storage.example.com:port/S1GNED", 302, nil),
            ("no host", Self.api, "https:///S1GNED", 302, nil),
            ("no host, query", Self.api, "https://?s=S1GNED", 302, nil),
            ("no host, port", Self.api, "https://:443/S1GNED", 302, nil),
            ("userinfo", Self.api, "https://user:S1GNED@storage.example.com/file", 302, nil),
            ("non HTTP", Self.api, "file:///tmp/S1GNED", 302, nil),
            ("downgrade", Self.api, "http://storage.example.com/S1GNED", 302, nil),
            ("local downgrade", Self.api, "http://localhost/S1GNED", 302, nil),
            ("remote HTTP", local, "http://storage.example.com/S1GNED", 302, nil),
        ]
        for test in cases {
            let transport = MockTransport { Self.redirect(test.location, status: test.status, from: $0) }
            let account = BasecampClient(
                tokenProvider: StaticTokenProvider("test-token"), userAgent: "test-suite",
                config: BasecampConfig(baseURL: test.base, developmentHTTPHosts: ["storage.test"]),
                transport: transport
            ).forAccount("999999999")
            if let resolved = test.resolved {
                let location = try await account.resolveDownloadURL(Self.source)
                XCTAssertEqual(location.url.absoluteString, resolved, test.name)
            } else {
                let error = await failure { try await account.resolveDownloadURL(Self.source) }
                XCTAssertEqual(error?.httpStatusCode, test.status, test.name)
                XCTAssertFalse(String(reflecting: error).contains("S1GNED"), test.name)
            }
            XCTAssertEqual(transport.requests.count, 1, test.name)
        }
    }

    func testAFileServedDirectlyIsAUsageErrorNamingDownloadURL() async {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 200, data: Data("file".utf8)))
        let error = await failure { try await account.resolveDownloadURL(Self.source) }
        guard case .usage(_, let hint)? = error else { return XCTFail("got \(String(describing: error))") }
        XCTAssertTrue(hint?.contains("downloadURL") == true)
    }

    func testRefusesAnUnusableURLBeforeSending() async {
        let transport = MockTransport { Self.redirect(Self.signed, from: $0) }
        let account = makeTestAccountClient(transport: transport)
        for input in ["", "/relative", "://bad", "file:///tmp/f", "https:///f", "https://?f", "https://:443/f", "https:/f"] {
            let error = await failure { try await account.resolveDownloadURL(input) }
            guard case .usage? = error else { return XCTFail("\(input): got \(String(describing: error))") }
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testRetriesAsADownloadsFirstHopDoesAndShowsHooksNoQuery() async {
        final class Spy: BasecampHooks, @unchecked Sendable {
            private let lock = NSLock()
            private var _log: [String] = []
            var log: [String] { lock.withLock { _log } }
            private func add(_ entry: String) { lock.withLock { _log.append(entry) } }
            func onOperationStart(_ info: OperationInfo) { add("start \(info.operation) \(info.isMutation)") }
            func onOperationEnd(_ info: OperationInfo, result: OperationResult) { add("end \(info.operation)") }
            func onRequestStart(_ info: RequestInfo) { add("request \(info.url)") }
            func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) {
                add("retry \(info.url)")
            }
        }
        let url = "\(Self.api)/999999999/blobs/k/download/f.mp4"
        for status in [401, 403, 404, 429, 500, 502, 503, 504] {
            let spy = Spy()
            let sends = LockedValue(0)
            let transport = MockTransport { request in
                sends.mutate { $0 += 1 } == 1
                    ? (Data(#"{"error":"refused"}"#.utf8), makeHTTPResponse(
                        url: request.url!.absoluteString, statusCode: status, headers: ["Retry-After": "0"]))
                    : Self.redirect(Self.signed, from: request)
            }
            let account = makeTestAccountClient(transport: transport, enableRetry: true, hooks: spy)
            let retried = [429, 502, 503, 504].contains(status)
            let error = await failure { try await account.resolveDownloadURL("\(url)?s=S1GNED") }
            XCTAssertEqual(error?.httpStatusCode, retried ? nil : status)
            XCTAssertEqual(
                spy.log,
                ["start ResolveDownloadURL false", "request \(url)"]
                    + (retried ? ["retry \(url)", "request \(url)"] : []) + ["end ResolveDownloadURL"],
                "\(status)")
        }
    }

    // MARK: - Under an app executor

    func testAnExecutorSendsTheHopOnceAndItsRedirectIsTheAnswer() async throws {
        let executor = TestExecutor(status: 302, headers: ["Location": Self.signed])
        let storage = MockTransport(statusCode: 200)
        let account = try makeExecutorClient(executor, signedDownloadTransport: storage).forAccount("999999999")
        let location = try await account.resolveDownloadURL(Self.source)

        XCTAssertEqual(location.url.absoluteString, Self.signed)
        XCTAssertEqual(storage.requests.count, 0)
        XCTAssertEqual(executor.count, 1)
        let request = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(request.operation.operation, "ResolveDownloadURL")
        XCTAssertEqual(request.retryPolicy.retryOn, [429, 502, 503, 504])
        XCTAssertNil(request.header("Authorization"))
    }

    func testAnExecutorThatFollowedTheRedirectIsAUsageErrorWithoutTheAddress() async throws {
        let executor = TestExecutor { _ in
            ExecutorResponse(status: 200, body: Data("file".utf8), url: URL(string: Self.signed))
        }
        let account = try makeExecutorClient(executor).forAccount("999999999")
        let error = await failure { try await account.resolveDownloadURL(Self.source) }
        guard case .usage(_, let hint)? = error else { return XCTFail("got \(String(describing: error))") }
        XCTAssertTrue(hint?.contains("RequestExecutor") == true)
        XCTAssertFalse(String(reflecting: error).contains("S1GNED"))
    }

    func testAnExecutorsFailureNeverCarriesTheAddress() async throws {
        struct Leaks: Error { let url: String }
        let executor = TestExecutor { _ in throw Leaks(url: Self.signed) }
        let account = try makeExecutorClient(executor).forAccount("999999999")
        let error = await failure { try await account.resolveDownloadURL(Self.source) }
        guard case .network? = error else { return XCTFail("got \(String(describing: error))") }
        XCTAssertFalse(String(reflecting: error).contains("S1GNED"))
    }

    /// A wrapped default executor knows the hop by its operation: it returns
    /// the redirect and retries by §14's set, even for a request rebuilt from
    /// its public fields.
    func testAWrappedDefaultExecutorHandsBackTheRedirect() async throws {
        let sends = LockedValue(0)
        let hop1 = MockTransport { request in
            sends.mutate { $0 += 1 } == 1
                ? (Data(), makeHTTPResponse(
                    url: request.url!.absoluteString, statusCode: 502, headers: ["Retry-After": "0"]))
                : Self.redirect(Self.signed, from: request)
        }
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: Self.api), transport: hop1)
        let wrapper = TestExecutor {
            try await inner.execute(ExecutorRequest(
                operation: $0.operation, method: $0.method, url: $0.url, headers: $0.headers, idempotent: true))
        }
        let location = try await makeExecutorClient(wrapper).forAccount("999999999").resolveDownloadURL(Self.source)

        XCTAssertEqual(location.url.absoluteString, Self.signed)
        XCTAssertEqual(hop1.requests.map(\.followsRedirects), [false, false], "502 is in the download set: retried once")
    }
}

private final class LockedValue<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value
    init(_ value: Value) { self.value = value }
    func mutate(_ change: (inout Value) -> Void) -> Value {
        lock.withLock {
            change(&value)
            return value
        }
    }
}
