import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §14 "Hop Transports": download hop 2, to the signed storage URL, is
/// not an API request. It goes on a transport the SDK builds, carrying none of
/// the caller's request-level layers, unless the caller's transport names one
/// in `signedDownloadTransport`.
final class SignedDownloadTransportTests: XCTestCase {
    private static let source = "https://3.basecampapi.com/999999999/blobs/abc/download/report.txt"

    /// An app's transport that authenticates every request it carries itself,
    /// as a transport wrapping an app's networking stack does. It answers hop 1
    /// with a redirect to `location` and never overrides
    /// `signedDownloadTransport`.
    private final class AppAuthenticatingTransport: Transport, @unchecked Sendable {
        private let lock = NSLock()
        private var _requests: [URLRequest] = []
        private let location: String
        var requests: [URLRequest] { lock.withLock { _requests } }

        init(location: String) { self.location = location }

        private func serve(_ request: URLRequest) -> (Data, URLResponse) {
            var authenticated = request
            authenticated.setValue("Bearer app-secret", forHTTPHeaderField: "Authorization")
            lock.withLock { _requests.append(authenticated) }
            return (Data(), makeHTTPResponse(
                url: request.url!.absoluteString, statusCode: 302, headers: ["Location": location]))
        }

        func data(for request: URLRequest) async throws -> (Data, URLResponse) { serve(request) }
        func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) { serve(request) }
    }

    /// The same, naming its own hop-2 transport.
    private final class NamingTransport: Transport, @unchecked Sendable {
        let hop1: AppAuthenticatingTransport
        let storage: MockTransport

        init(hop1: AppAuthenticatingTransport, storage: MockTransport) {
            self.hop1 = hop1
            self.storage = storage
        }

        func data(for request: URLRequest) async throws -> (Data, URLResponse) { try await hop1.data(for: request) }
        func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
            try await hop1.dataNoRedirect(for: request)
        }
        var signedDownloadTransport: any Transport { storage }
    }

    private static func account(_ transport: any Transport, baseURL: String = "https://3.basecampapi.com") -> AccountClient {
        BasecampClient(
            tokenProvider: StaticTokenProvider("sdk-token"), userAgent: "test-suite",
            config: BasecampConfig(baseURL: baseURL, enableRetry: false),
            transport: transport
        ).forAccount("999999999")
    }

    func testAConformerNamingAHop2TransportGetsHop2OnIt() async throws {
        let signed = "https://storage.example.com/blob?sig=secret-signature"
        let hop1 = AppAuthenticatingTransport(location: signed)
        let storage = MockTransport(statusCode: 200, data: Data("file".utf8), headers: ["Content-Type": "text/plain"])

        let result = try await Self.account(NamingTransport(hop1: hop1, storage: storage)).downloadURL(Self.source)

        XCTAssertEqual(result.body, Data("file".utf8))
        XCTAssertEqual(hop1.requests.count, 1, "hop 1 only")
        XCTAssertEqual(storage.requests.map { $0.request.url?.absoluteString }, [signed])
        let hop2 = try XCTUnwrap(storage.requests.first)
        XCTAssertNil(hop2.request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertFalse(hop2.followsRedirects)
        XCTAssertEqual(hop2.request.timeoutInterval, 30, "the SDK's configured timeout")
    }

    func testAnExecutorClientSendsHop2OnTheTransportItNamesAsGiven() async throws {
        let signed = "https://storage.example.com/blob?sig=secret-signature"
        let executor = TestExecutor(status: 302, headers: ["Location": signed])
        // Names no hop-2 transport of its own (the shared bare session): given
        // to the executor client, it carries hop 2 itself all the same.
        let storage = RecordingStorageTransport()
        let client = try BasecampClient(
            executor: executor, userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"),
            signedDownloadTransport: storage)

        let result = try await client.forAccount("999999999").downloadURL(Self.source)

        XCTAssertEqual(result.body, Data("file".utf8))
        XCTAssertEqual(executor.count, 1, "hop 1 alone goes through the executor")
        XCTAssertEqual(storage.requests.map { $0.url?.absoluteString }, [signed])
        let hop2 = try XCTUnwrap(storage.requests.first)
        XCTAssertEqual(hop2.allHTTPHeaderFields ?? [:], [:], "bare: no Authorization, no User-Agent, nothing")
        XCTAssertFalse(hop2.httpShouldHandleCookies)
        XCTAssertEqual(hop2.timeoutInterval, 30)
    }

    /// Records each request and answers 200; never overrides
    /// `signedDownloadTransport`.
    private final class RecordingStorageTransport: Transport, @unchecked Sendable {
        private let lock = NSLock()
        private var _requests: [URLRequest] = []
        var requests: [URLRequest] { lock.withLock { _requests } }

        func data(for request: URLRequest) async throws -> (Data, URLResponse) {
            XCTFail("hop 2 goes on dataNoRedirect")
            return try await dataNoRedirect(for: request)
        }

        func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
            lock.withLock { _requests.append(request) }
            return (Data("file".utf8), makeHTTPResponse(url: request.url!.absoluteString, statusCode: 200))
        }
    }

    // MARK: - The bare configuration

    func testTheHop2ConfigurationDropsRequestLevelLayersAndKeepsTheConnection() throws {
        final class AppProtocol: URLProtocol {}
        let base = URLSessionConfiguration.default
        base.httpAdditionalHeaders = ["Authorization": "Bearer app-secret", "X-App": "1"]
        base.httpCookieStorage = HTTPCookieStorage.shared
        base.httpShouldSetCookies = true
        base.httpCookieAcceptPolicy = .always
        base.urlCredentialStorage = URLCredentialStorage.shared
        base.urlCache = URLCache(memoryCapacity: 1 << 20, diskCapacity: 0)
        base.protocolClasses = [AppProtocol.self] + (base.protocolClasses ?? [])
        let proxy: [AnyHashable: Any] = ["HTTPEnable": 1, "HTTPProxy": "proxy.example", "HTTPPort": 8080]
        base.connectionProxyDictionary = proxy
        base.timeoutIntervalForRequest = 7
        base.timeoutIntervalForResource = 70
        base.allowsCellularAccess = false

        let bare = signedDownloadConfiguration(from: base)

        XCTAssertNil(bare.httpAdditionalHeaders)
        XCTAssertNil(bare.httpCookieStorage)
        XCTAssertFalse(bare.httpShouldSetCookies)
        XCTAssertEqual(bare.httpCookieAcceptPolicy, .never)
        XCTAssertNil(bare.urlCredentialStorage)
        XCTAssertNil(bare.urlCache)
        XCTAssertEqual(bare.requestCachePolicy, .reloadIgnoringLocalCacheData)
        XCTAssertFalse((bare.protocolClasses ?? []).contains { $0 == AppProtocol.self }, "the app's URLProtocol is gone")
        XCTAssertEqual(
            (bare.protocolClasses ?? []).map(ObjectIdentifier.init),
            (URLSessionConfiguration.default.protocolClasses ?? []).map(ObjectIdentifier.init),
            "the platform's handlers stay")
        XCTAssertEqual(bare.connectionProxyDictionary?["HTTPProxy"] as? String, "proxy.example")
        XCTAssertEqual(bare.connectionProxyDictionary?["HTTPPort"] as? Int, 8080)
        XCTAssertEqual(bare.timeoutIntervalForRequest, 7)
        XCTAssertEqual(bare.timeoutIntervalForResource, 70)
        XCTAssertFalse(bare.allowsCellularAccess)

        XCTAssertEqual(base.httpAdditionalHeaders?["X-App"] as? String, "1", "the caller's configuration is not changed")
        XCTAssertNotNil(base.httpCookieStorage)
        XCTAssertNotNil(base.urlCache)
        XCTAssertTrue((base.protocolClasses ?? []).contains { $0 == AppProtocol.self })
    }

    func testTheSDKsSharedHop2SessionIsBare() {
        let configuration = SignedDownloadTransport.shared.session.configuration
        XCTAssertNil(configuration.httpAdditionalHeaders)
        XCTAssertNil(configuration.httpCookieStorage)
        XCTAssertFalse(configuration.httpShouldSetCookies)
        XCTAssertNil(configuration.urlCredentialStorage)
        XCTAssertNil(configuration.urlCache)
        XCTAssertNil(SignedDownloadTransport.shared.session.delegate)
    }

    func testWhichTransportCarriesHop2() throws {
        let shared = SignedDownloadTransport.shared
        XCTAssertTrue(URLSessionTransport().signedDownloadTransport as AnyObject === shared,
                      "URLSessionTransport() uses the SDK's shared bare session")
        XCTAssertTrue(AppAuthenticatingTransport(location: "x").signedDownloadTransport as AnyObject === shared,
                      "a conformer naming none gets the SDK's shared bare session")

        final class PinningDelegate: NSObject, URLSessionDelegate {}
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpAdditionalHeaders = ["X-App": "1"]
        let callers = URLSession(configuration: configuration, delegate: PinningDelegate(), delegateQueue: nil)
        defer { callers.invalidateAndCancel() }
        let transport = URLSessionTransport(session: callers)
        let derived = try XCTUnwrap(transport.signedDownloadTransport as? SignedDownloadTransport)
        XCTAssertFalse(derived === shared)
        XCTAssertFalse(derived.session === callers, "never the caller's session")
        XCTAssertNil(derived.session.delegate, "no caller delegate on hop 2")
        XCTAssertNil(derived.session.configuration.httpAdditionalHeaders)
        let copy = transport
        XCTAssertTrue(copy.signedDownloadTransport as AnyObject === derived, "one derived session per transport, not per call")
        XCTAssertTrue(derived.signedDownloadTransport as AnyObject === derived)
    }

    /// The derived session lives as long as the transport: it goes with the
    /// last copy, so a client per account doesn't leave a session behind.
    func testTheDerivedHop2TransportGoesWithItsTransport() throws {
        let callers = URLSession(configuration: .ephemeral)
        defer { callers.invalidateAndCancel() }
        weak var derived: SignedDownloadTransport?
        do {
            let transport = URLSessionTransport(session: callers)
            derived = transport.signedDownloadTransport as? SignedDownloadTransport
            XCTAssertNotNil(derived)
        }
        XCTAssertNil(derived, "released, and its session invalidated, with the transport")
    }

    #if canImport(Network)
    func testAConformerThatNamesNoHop2TransportSeesHop1Only() async throws {
        let server = try await LocalHTTPServer(respond: { _, _ in .raw(
            "HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 4\r\nConnection: close\r\n\r\nfile") })
        defer { server.stop() }
        let signed = "http://127.0.0.1:\(server.port)/blob?sig=secret-signature"
        let app = AppAuthenticatingTransport(location: signed)

        let result = try await Self.account(app).downloadURL(Self.source)

        XCTAssertEqual(result.body, Data("file".utf8))
        XCTAssertEqual(app.requests.map { $0.url?.path }, ["/999999999/blobs/abc/download/report.txt"],
                       "the app's transport, which authenticates whatever it carries, sees hop 1 alone")
        XCTAssertEqual(server.requests.count, 1)
        let hop2 = try XCTUnwrap(server.requests.first)
        XCTAssertEqual(hop2[":path"], "/blob?sig=secret-signature")
        XCTAssertNil(hop2["authorization"])
    }

    /// URLSessionTransport(session:): hop 1 rides the caller's session, its
    /// default headers and cookie storage included; hop 2 rides a session
    /// derived from that configuration with neither.
    func testACallersSessionKeepsItsHeadersAndCookiesOffHop2() async throws {
        let server = try await LocalHTTPServer(respond: { path, port in
            path.hasPrefix("/signed")
                ? .raw("HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 4\r\nConnection: close\r\n\r\nfile")
                : .raw("HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:\(port)/signed?sig=secret-signature\r\n"
                    + "Set-Cookie: app_session=cookie-secret; Path=/\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
        })
        defer { server.stop() }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpAdditionalHeaders = ["X-App-Secret": "header-secret"]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let account = Self.account(
            URLSessionTransport(session: session), baseURL: "http://127.0.0.1:\(server.port)")

        let result = try await account.downloadURL(
            "http://127.0.0.1:\(server.port)/999999999/blobs/abc/download/report.txt")

        XCTAssertEqual(result.body, Data("file".utf8))
        XCTAssertEqual(server.requests.map { $0[":path"] ?? "" }, [
            "/999999999/blobs/abc/download/report.txt", "/signed?sig=secret-signature",
        ])
        let hop1 = server.requests[0], hop2 = server.requests[1]
        XCTAssertEqual(hop1["x-app-secret"], "header-secret", "hop 1 keeps the caller's session as it is")
        XCTAssertEqual(hop1["authorization"], "Bearer sdk-token")
        XCTAssertNil(hop2["x-app-secret"], "the caller's default headers stay off hop 2")
        XCTAssertNil(hop2["cookie"], "the caller's cookie storage stays off hop 2")
        XCTAssertNil(hop2["authorization"])
    }
    #endif
}
