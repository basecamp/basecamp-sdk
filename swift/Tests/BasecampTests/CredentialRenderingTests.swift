import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// Credential headers and the URLs a transport failure names stay out of what
/// the SDK renders: a header-redaction helper (parity with Go, TypeScript and
/// Ruby), a prepared request that renders no header, a credential a header
/// cannot carry refused before anything is sent, and a transport failure that
/// names a URL off the API origin by its origin alone.
final class CredentialRenderingTests: XCTestCase {
    private static let secret = "SECRETVALUE"

    /// Every error a hook hears, as text.
    private final class HeardErrors: BasecampHooks, @unchecked Sendable {
        private let lock = NSLock()
        private var _texts: [String] = []
        var texts: [String] { lock.withLock { _texts } }

        private func hear(_ error: (any Error)?) {
            guard let error else { return }
            var dumped = ""
            dump(error, to: &dumped)
            lock.withLock { _texts += [String(describing: error), String(reflecting: error), dumped] }
        }

        func onOperationStart(_ info: OperationInfo) {}
        func onOperationEnd(_ info: OperationInfo, result: OperationResult) { hear(result.error) }
        func onRequestStart(_ info: RequestInfo) { lock.withLock { _texts.append(info.url) } }
        func onRequestEnd(_ info: RequestInfo, result: RequestResult) {}
        func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) { hear(error) }
    }

    /// Every way a caller or a logger renders an error, through the
    /// `.network` cause and the `NSError` underlying chain.
    private static func renderings(_ error: any Error) -> [String] {
        let nsError = error as NSError
        var dumped = ""
        dump(error, to: &dumped)
        var out = [
            String(describing: error), String(reflecting: error), error.localizedDescription,
            nsError.description, String(describing: nsError.userInfo), dumped,
            (error as? BasecampError)?.hint ?? "", (error as? BasecampError)?.message ?? "",
        ]
        if case .network(_, let cause?)? = error as? BasecampError { out += renderings(cause) }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError { out += renderings(underlying) }
        return out
    }

    private static func assertNothingContains(
        _ needle: String, _ texts: [String], _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        for text in texts {
            XCTAssertFalse(text.contains(needle), "\(context): \(needle) reached \(text)", file: file, line: line)
        }
    }

    private static func ok(_ request: URLRequest) -> (Data, URLResponse) {
        (Data("[]".utf8), HTTPURLResponse(
            url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"])!)
    }

    private struct Token: TokenProvider {
        let value: String
        func accessToken() async throws -> String { value }
    }

    private struct CookieAuth: AuthStrategy {
        let value: String
        func authenticate(_ request: inout URLRequest) async throws {
            request.setValue("session=\(value)", forHTTPHeaderField: "Cookie")
        }
    }

    private struct ProviderFailure: Error, Equatable {}

    private struct FailingToken: TokenProvider {
        func accessToken() async throws -> String { throw ProviderFailure() }
    }

    private static func client(
        _ auth: any AuthStrategy, transport: MockTransport, hooks: (any BasecampHooks)? = nil, retry: Bool = false
    ) -> BasecampClient {
        BasecampClient(
            auth: auth, userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: retry),
            hooks: hooks, transport: transport)
    }

    // MARK: - Header redaction

    func testSensitiveHeadersRedactsCredentialHeadersInAnyCase() {
        let headers = [
            "Authorization": "Bearer \(Self.secret)",
            "cookie": "session=\(Self.secret)",
            "SET-COOKIE": "session=\(Self.secret); Path=/",
            "X-Csrf-Token": Self.secret,
            "Content-Type": "application/json",
            "X-Request-Id": "req-1",
        ]
        let redacted = SensitiveHeaders.redacted(headers)

        XCTAssertEqual(redacted, [
            "Authorization": "[REDACTED]",
            "cookie": "[REDACTED]",
            "SET-COOKIE": "[REDACTED]",
            "X-Csrf-Token": "[REDACTED]",
            "Content-Type": "application/json",
            "X-Request-Id": "req-1",
        ])
        for name in ["authorization", "Cookie", "SET-COOKIE", "x-csrf-token"] {
            XCTAssertTrue(SensitiveHeaders.contains(name), name)
        }
        XCTAssertTrue(SensitiveHeaders.contains("AUTHORIZATION"))
        XCTAssertFalse(SensitiveHeaders.contains("Accept"))
        XCTAssertEqual(SensitiveHeaders.redacted([:]), [:])
    }

    // MARK: - A prepared request renders no header

    func testAPreparedRequestRendersItsMethodAndURLButNoHeader() async throws {
        let account = Self.client(BearerAuth(tokenProvider: Token(value: Self.secret)), transport: MockTransport())
            .forAccount("999999999")
        let prepared = try await account.attachments.prepareCreate(
            body: .data(Data("hello".utf8), contentType: "text/plain"), name: "a.txt")
        XCTAssertEqual(prepared.urlRequest.value(forHTTPHeaderField: "Authorization"), "Bearer \(Self.secret)",
                       "the request itself still carries the credential it was prepared with")

        var dumped = ""
        dump(prepared, to: &dumped)
        let texts = ["\(prepared)", String(describing: prepared), String(reflecting: prepared), dumped]
        Self.assertNothingContains(Self.secret, texts, "a prepared request's rendering")
        Self.assertNothingContains("a.txt", texts, "a prepared request's query")
        for text in texts {
            XCTAssertTrue(text.contains("POST"), "the method renders: \(text)")
            XCTAssertTrue(text.contains("https://3.basecampapi.com/999999999/attachments.json"), "origin and path render: \(text)")
        }
    }

    // MARK: - A credential a header cannot carry is refused before sending

    private static let unsendable: [(String, String)] = [
        ("LF", "x\n\(secret)"),
        ("CR", "x\r\(secret)"),
        ("CRLF", "x\r\nX-Other: \(secret)"),
        ("NUL", "x\u{0}\(secret)"),
        ("SOH", "x\u{1}\(secret)"),
        ("DEL", "x\u{7F}\(secret)"),
        ("non-ASCII", "x\u{E9}\(secret)"),
        ("emoji", "x\u{1F600}\(secret)"),
    ]

    private static func assertRefused(
        _ error: any Error, _ context: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        guard case .auth(let message, _, let requestId)? = error as? BasecampError else {
            return XCTFail("\(context): expected the auth error, got \(error)", file: file, line: line)
        }
        XCTAssertEqual(message, "auth strategy set a header that is not a valid header value", context, file: file, line: line)
        XCTAssertNil(requestId, context, file: file, line: line)
        XCTAssertNil((error as? BasecampError)?.httpStatusCode,
                     "\(context): nothing was sent, so there is no 401 to refresh on", file: file, line: line)
        assertNothingContains(secret, renderings(error), context, file: file, line: line)
    }

    func testABearerTokenAHeaderCannotCarryIsRefusedBeforeSending() async throws {
        for (name, token) in Self.unsendable {
            let transport = MockTransport { Self.ok($0) }
            let heard = HeardErrors()
            let client = Self.client(BearerAuth(tokenProvider: Token(value: token)), transport: transport, hooks: heard)
            let account = client.forAccount("999999999")

            do {
                _ = try await account.projects.list()
                XCTFail("\(name): the read should be refused")
            } catch {
                Self.assertRefused(error, name)
            }
            do {
                _ = try await account.downloadURL("https://3.basecampapi.com/999999999/blobs/abc/download/f.pdf")
                XCTFail("\(name): the download should be refused")
            } catch {
                Self.assertRefused(error, "\(name): download")
            }
            do {
                _ = try await account.attachments.prepareCreate(
                    body: .data(Data("x".utf8), contentType: "text/plain"), name: "a.txt")
                XCTFail("\(name): the prepare should be refused")
            } catch {
                Self.assertRefused(error, "\(name): prepare")
            }
            XCTAssertEqual(transport.requests.count, 0, "\(name): nothing was sent")
            Self.assertNothingContains(Self.secret, heard.texts, "\(name): hooks")
        }
    }

    func testAStrategysHeaderAHeaderCannotCarryIsRefusedBeforeSending() async throws {
        // CR and LF are left out, and NUL: Foundation drops such a value as it
        // is set (NUL on Linux), before anything can see it.
        for (name, value) in Self.unsendable where !name.contains("CR") && name != "LF" && name != "NUL" {
            let transport = MockTransport { Self.ok($0) }
            let heard = HeardErrors()
            let account = Self.client(CookieAuth(value: value), transport: transport, hooks: heard).forAccount("999999999")
            do {
                _ = try await account.projects.list()
                XCTFail("\(name): the read should be refused")
            } catch {
                Self.assertRefused(error, "cookie \(name)")
            }
            XCTAssertEqual(transport.requests.count, 0, "cookie \(name): nothing was sent")
            Self.assertNothingContains(Self.secret, heard.texts, "cookie \(name): hooks")
        }
    }

    /// A strategy whose second run sets a value a header cannot carry: the
    /// re-authentication before a retry is judged as the first run was.
    private final class RotatingCookie: AuthStrategy, @unchecked Sendable {
        private let lock = NSLock()
        private var runs = 0
        func authenticate(_ request: inout URLRequest) async throws {
            let run = lock.withLock { runs += 1; return runs }
            let value = run == 1 ? "good" : "x\u{1}\(CredentialRenderingTests.secret)"
            request.setValue("session=\(value)", forHTTPHeaderField: "Cookie")
        }
    }

    func testARetrysReauthenticationIsJudgedToo() async throws {
        let unavailable: @Sendable (URLRequest) async throws -> (Data, URLResponse) = { request in
            (Data(), HTTPURLResponse(
                url: request.url!, statusCode: 503, httpVersion: "HTTP/1.1", headerFields: ["Retry-After": "0"])!)
        }
        let reads = MockTransport(handler: unavailable)
        let account = Self.client(RotatingCookie(), transport: reads, retry: true).forAccount("999999999")
        do {
            _ = try await account.projects.list()
            XCTFail("the retry should be refused")
        } catch {
            Self.assertRefused(error, "read retry")
        }
        XCTAssertEqual(reads.requests.count, 1, "only the first attempt was sent")

        let downloads = MockTransport(handler: unavailable)
        let downloader = Self.client(RotatingCookie(), transport: downloads, retry: true).forAccount("999999999")
        do {
            _ = try await downloader.downloadURL("https://3.basecampapi.com/999999999/blobs/abc/download/f.pdf")
            XCTFail("the download retry should be refused")
        } catch {
            Self.assertRefused(error, "download retry")
        }
        XCTAssertEqual(downloads.requests.count, 1, "only the first attempt was sent")
    }

    func testADefaultExecutorRefusesTheSameCredential() async throws {
        let transport = MockTransport { Self.ok($0) }
        let executor = DefaultExecutor(
            auth: BearerAuth(tokenProvider: Token(value: "x\n\(Self.secret)")), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: transport)
        let account = try BasecampClient(
            executor: executor, userAgent: "test-suite", config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
            .forAccount("999999999")
        do {
            _ = try await account.projects.list()
            XCTFail("the read should be refused")
        } catch {
            Self.assertRefused(error, "default executor")
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testACredentialAHeaderCarriesStillSends() async throws {
        for token in ["ordinary-token_1.2~3+/=", "with\ttab and space"] {
            let transport = MockTransport { Self.ok($0) }
            let account = Self.client(BearerAuth(tokenProvider: Token(value: token)), transport: transport)
                .forAccount("999999999")
            _ = try await account.projects.list()
            XCTAssertEqual(transport.lastRequest?.request.value(forHTTPHeaderField: "Authorization"), "Bearer \(token)")
        }
    }

    func testAProvidersOwnFailurePassesThroughAsItWas() async throws {
        let transport = MockTransport { Self.ok($0) }
        let account = Self.client(BearerAuth(tokenProvider: FailingToken()), transport: transport).forAccount("999999999")
        do {
            _ = try await account.projects.list()
            XCTFail("the read should fail")
        } catch {
            XCTAssertEqual(error as? ProviderFailure, ProviderFailure(), "the provider's own failure: \(error)")
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testAServersOwn401KeepsItsStatus() {
        let refused = BasecampError.fromHTTPResponse(
            status: 401, data: nil, headers: [:], requestId: nil, retryAfter: nil)
        XCTAssertEqual(refused.httpStatusCode, 401)
    }

    // MARK: - A transport failure names a URL off the API origin by its origin

    private static func failing(_ code: URLError.Code, at url: String) -> URLError {
        URLError(code, userInfo: [
            NSURLErrorFailingURLErrorKey: URL(string: url)!,
            NSURLErrorFailingURLStringErrorKey: url,
            NSLocalizedDescriptionKey: "could not finish \(url)",
        ])
    }

    private static let apiURL = "https://3.basecampapi.com/999999999/projects.json"

    func testAFollowedHopsFailureNamesItsOriginAlone() async throws {
        let hops = [
            ("storage host", "https://storage.example.com/blobs/SECRETPATH?signature=\(Self.secret)", "https://storage.example.com"),
            ("API origin, another path", "https://3.basecampapi.com/rails/blobs/SECRETPATH?signature=\(Self.secret)",
             "https://3.basecampapi.com"),
            ("API origin with userinfo", "https://user:pw@3.basecampapi.com/999999999/projects.json?x=\(Self.secret)",
             "https://3.basecampapi.com"),
        ]
        for (name, hop, origin) in hops {
            let heard = HeardErrors()
            let transport = MockTransport { _ in throw Self.failing(.timedOut, at: hop) }
            let client = Self.client(
                BearerAuth(tokenProvider: Token(value: "token")), transport: transport, hooks: heard, retry: true)
            let policy = RetryConfig(maxAttempts: 2, baseDelayMs: 1, backoff: .constant, retryOn: [])
            do {
                _ = try await client.httpClient.performRequest(method: "GET", url: Self.apiURL, retryConfig: policy)
                XCTFail("\(name): the request should fail")
            } catch {
                guard case .network(_, let cause)? = error as? BasecampError else {
                    return XCTFail("\(name): expected .network, got \(error)")
                }
                let urlError = try XCTUnwrap(cause as? URLError, name)
                XCTAssertEqual(urlError.code, .timedOut, name)
                XCTAssertEqual(urlError.failingURL?.absoluteString, origin, "\(name): named by its origin")
                XCTAssertEqual(urlError.userInfo[NSURLErrorFailingURLStringErrorKey] as? String, origin, name)
                let texts = Self.renderings(error) + heard.texts.filter { $0 != Self.apiURL }
                Self.assertNothingContains("SECRETPATH", texts, name)
                Self.assertNothingContains(Self.secret, texts, name)
                Self.assertNothingContains("/blobs", texts, name)
            }
            XCTAssertEqual(transport.requests.count, 2, "\(name): the failure was retried")
        }
    }

    func testACancelledHopIsStillACancellationNamedByItsOrigin() async throws {
        let hop = "https://storage.example.com/blobs/SECRETPATH?signature=\(Self.secret)"
        let transport = MockTransport { _ in throw Self.failing(.cancelled, at: hop) }
        let client = Self.client(BearerAuth(tokenProvider: Token(value: "token")), transport: transport)
        do {
            _ = try await client.httpClient.performRequest(method: "GET", url: Self.apiURL)
            XCTFail("the request should fail")
        } catch {
            XCTAssertTrue(HTTPClient.isCancellation(error))
            let urlError = try XCTUnwrap(error as? URLError)
            XCTAssertEqual(urlError.failingURL?.absoluteString, "https://storage.example.com")
            Self.assertNothingContains("SECRETPATH", Self.renderings(error), "cancellation")
        }
    }

    func testAnAPIRequestsFailureKeepsItsOriginAndPathButNotItsQuery() async throws {
        let failingURL = Self.apiURL + "?page=\(Self.secret)"
        let transport = MockTransport { _ in throw Self.failing(.timedOut, at: failingURL) }
        let client = Self.client(BearerAuth(tokenProvider: Token(value: "token")), transport: transport)
        do {
            _ = try await client.httpClient.performRequest(method: "GET", url: failingURL)
            XCTFail("the request should fail")
        } catch {
            guard case .network(_, let cause)? = error as? BasecampError else { return XCTFail("\(error)") }
            XCTAssertEqual((cause as? URLError)?.failingURL?.absoluteString, Self.apiURL)
            Self.assertNothingContains(Self.secret, Self.renderings(error), "API request")
        }
    }

    func testAFollowUpPagesHopFailureNamesItsOriginAlone() async throws {
        let hop = "https://storage.example.com/blobs/SECRETPATH?signature=\(Self.secret)"
        let transport = MockTransport { _ in throw Self.failing(.timedOut, at: hop) }
        let client = Self.client(BearerAuth(tokenProvider: Token(value: "token")), transport: transport)
        do {
            _ = try await client.httpClient.fetchPage(url: Self.apiURL + "?page=2")
            XCTFail("the page should fail")
        } catch {
            let urlError = try XCTUnwrap(error as? URLError)
            XCTAssertEqual(urlError.failingURL?.absoluteString, "https://storage.example.com")
            Self.assertNothingContains("SECRETPATH", Self.renderings(error), "follow-up page")
        }
    }

    func testTheDefaultExecutorNamesAHopByItsOriginAndItsOwnRequestByItsPath() throws {
        let hop = DefaultExecutor.typedOutcome(
            Self.failing(.networkConnectionLost, at: "https://storage.example.com/blobs/SECRETPATH"),
            apiOrigin: "https://3.basecampapi.com", requested: Self.apiURL)
        guard case .network(_, let hopCause)? = hop as? BasecampError else { return XCTFail("\(hop)") }
        XCTAssertEqual((hopCause as? URLError)?.failingURL?.absoluteString, "https://storage.example.com")

        let own = DefaultExecutor.typedOutcome(
            Self.failing(.networkConnectionLost, at: Self.apiURL + "?page=2"),
            apiOrigin: "https://3.basecampapi.com", requested: Self.apiURL + "?page=2")
        guard case .network(_, let ownCause)? = own as? BasecampError else { return XCTFail("\(own)") }
        XCTAssertEqual((ownCause as? URLError)?.failingURL?.absoluteString, Self.apiURL)
    }
}
