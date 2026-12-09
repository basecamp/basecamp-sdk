import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampURLResolution

/// `BasecampConfig.webOrigins` (SPEC §24 step 2, §25 `acceptedOrigins`): a
/// link on a listed origin is taken, and sent to the base URL's origin; the
/// listed origin never hears of it.
private let base = "https://staging-3.example.test"
private let path = "/999/buckets/5/recordings/42/subscription"

final class WebOriginsTests: XCTestCase {
    private func account(
        _ webOrigins: Set<String>, id: String = "999",
        transport: MockTransport = MockTransport(statusCode: 204)
    ) -> AccountClient {
        BasecampClient(
            tokenProvider: StaticTokenProvider("test-token"),
            userAgent: "test-suite",
            config: BasecampConfig(
                baseURL: base, enableRetry: false, developmentHTTPHosts: ["Dev.example.test"],
                webOrigins: webOrigins),
            transport: transport
        ).forAccount(id)
    }

    func testALinkOnAListedOriginGoesToTheBaseURLsOriginWithTheCredential() async throws {
        for origin in [
            "https://app.example.test", "https://APP.example.test/", "https://app.example.test:443",
            "https://web.example.test:8443", "http://3.basecamp.localhost:3001",
            "http://dev.example.test:3001",
        ] {
            let transport = MockTransport(statusCode: 204)
            let link = SubscriptionLink((origin.hasSuffix("/") ? String(origin.dropLast()) : origin) + path)
            try await account([origin], transport: transport).subscriptions.unsubscribeByLink(link)
            XCTAssertEqual(transport.requests.map { $0.request.url?.absoluteString }, [base + path], origin)
            XCTAssertEqual(
                transport.lastRequest?.request.value(forHTTPHeaderField: "Authorization"),
                "Bearer test-token", origin)
        }
    }

    func testTheMatchIsExactAndARefusalSendsNothing() async {
        let transport = MockTransport(statusCode: 204)
        let app = "https://app.example.test"
        let links = [
            "https://x.app.example.test", "https://example.test", "https://app.example.test.evil.test",
            "https://app.example.test.", "https://app.example.test:8443", "http://app.example.test",
            "https://u@app.example.test", "https://app.basecamp.com",
        ].map { $0 + path } + [
            app + "/1234/buckets/5/recordings/42/subscription", app + "/999/my/bookmarks/x", app + path + "?x=1",
        ]
        for link in links { await refused(link, by: account([app], transport: transport)) }
        await refused(app + path, by: account([], transport: transport))
        XCTAssertTrue(transport.requests.isEmpty)
    }

    private func refused(_ link: String, by account: AccountClient) async {
        do {
            try await account.subscriptions.unsubscribeByLink(SubscriptionLink(link))
            XCTFail("accepted \(link)")
        } catch BasecampError.usage {
        } catch {
            XCTFail("\(link): \(error)")
        }
    }

    /// The initializer traps on exactly these, which a test can't catch.
    func testAMalformedEntryIsRefused() {
        for entry in [
            "", "app.example.test", "https://", "https://*.example.test", "https://app.example.test/999",
            "https://app.example.test//", "https://app.example.test?x", "https://app.example.test#x",
            "https://u:p@app.example.test", "https://app.example.test:0", "https://app.example.test:",
            "ftp://app.example.test", " https://app.example.test", "http://app.example.test",
        ] {
            XCTAssertNotNil(Origins.refusal(of: entry, developmentHosts: ["dev.example.test"]), entry)
        }
        XCTAssertNil(Origins.refusal(of: "http://dev.example.test", developmentHosts: ["dev.example.test"]))
    }

    func testReplacingTheUserAgentKeepsTheList() {
        let config = BasecampConfig(webOrigins: ["https://app.example.test"])
        XCTAssertEqual(config.withUserAgent("x").webOrigins, ["https://app.example.test"])
    }

    func testItIsTheResolversDefaultWhichACallsOriginsAddTo() throws {
        let account = account(["https://app.example.test"], id: "1234567")
        let app = "https://app.example.test/1234567/buckets/1/todos/2"
        let call = "https://call.example.test/1234567/buckets/1/todos/2"
        func isResource(_ url: String, _ origins: [String] = []) throws -> Bool {
            if case .resource = try account.resolveURL(url, origins: origins) { return true } else { return false }
        }
        XCTAssertTrue(try isResource(app))
        XCTAssertTrue(try isResource(app, ["https://call.example.test"]))
        XCTAssertTrue(try isResource(call, ["https://call.example.test"]))
        XCTAssertFalse(try isResource(call))
    }
}
