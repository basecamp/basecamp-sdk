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

    /// The initializer traps on exactly these, which a test can't catch; see
    /// `ConfigEntryCheckParityTests` for how its code path is held to the check.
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

    /// The public check (SPEC §24 "Web Origins") names the entry and why.
    func testThePublicCheckEchoesTheEntryAndAReason() {
        for entry in [
            "", "app.example.test", "https://app.example.test/999", "https://u@app.example.test",
            "https://*.example.test", "http://app.example.test", "https://app.exämple.test",
        ] {
            let refusal = BasecampConfig.refusal(webOrigin: entry)
            XCTAssertEqual(refusal?.entry, entry, "accepted \"\(entry)\"")
            XCTAssertFalse(refusal?.reason.isEmpty ?? true, entry)
        }
        for entry in [
            "https://app.example.test", "https://APP.example.test:8443/", "http://localhost:3000",
            "http://3.basecamp.localhost:3001",
        ] {
            XCTAssertNil(BasecampConfig.refusal(webOrigin: entry), entry)
        }
        XCTAssertNotNil(BasecampConfig.refusal(webOrigin: "http://dev.example.test"))
        XCTAssertNil(BasecampConfig.refusal(webOrigin: "http://dev.example.test", developmentHosts: ["dev.example.test"]))
        XCTAssertNil(BasecampConfig.refusal(webOrigin: "http://DEV.example.test:3001", developmentHosts: ["Dev.Example.Test"]))
    }

    /// A development-host entry the host check refuses does not count, so an
    /// app can pass its unfiltered list and get the answer for the
    /// configuration it builds after filtering it.
    func testAnInvalidDevelopmentHostIsIgnored() {
        XCTAssertNotNil(BasecampConfig.refusal(webOrigin: "http://dev.example.test:3001", developmentHosts: ["dev.example.test:3001"]))
        XCTAssertNotNil(BasecampConfig.refusal(webOrigin: "http://dev.example.test", developmentHosts: ["http://dev.example.test"]))
        XCTAssertNil(BasecampConfig.refusal(
            webOrigin: "http://dev.example.test", developmentHosts: ["dev.example.test:3001", "dev.example.test"]))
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

/// The initializer traps (`preconditionFailure`) on a refused entry, which
/// XCTest cannot catch, so parity with the public checks is held at the one
/// function the initializer traps on: `BasecampConfig.firstRefusal`. The
/// initializer does nothing else with the entries, so over this table
/// "the initializer refuses the entry" is "firstRefusal returns a refusal",
/// and that must be exactly when the public check returns one, with the
/// same refusal.
final class ConfigEntryCheckParityTests: XCTestCase {
    static let hostCandidates = [
        "dev.example.test", "Dev.Example.TEST", "localhost", "192.168.1.5", "3.basecamp.10.0.1.1.nip.io",
        "", " ", "dev.example.test ", "*", "*.example.test", "http://dev.example.test", "dev.example.test:3001",
        "dev.example.test/x", "dev.example.test?q", "dev.example.test#f", "dev.example.test\\x",
        "u@dev.example.test", "[::1]", "::1", "a b", "dév.test", "dev\u{7f}.test", "dev..test",
    ]

    static let originCandidates = [
        "https://app.example.test", "https://APP.Example.test", "HTTPS://app.example.test", "https://app.example.test/",
        "https://app.example.test:8443", "http://localhost:3000", "http://3.basecamp.localhost:3001",
        "http://dev.example.test", "http://DEV.example.test:3001", "http://app.example.test",
        "", " ", " https://app.example.test", "app.example.test", "ftp://app.example.test", "https://",
        "https://*.example.test", "https://app.example.test/999", "https://app.example.test//",
        "https://app.example.test?x", "https://app.example.test#x", "https://u:p@app.example.test",
        "https://app.example.test:0", "https://app.example.test:", "https://app.exämple.test",
    ]

    /// The listed hosts the origin rows are judged against.
    static let hostLists: [Set<String>] = [[], ["dev.example.test"], ["Dev.Example.Test"]]

    func testTheInitializersDecisionIsThePublicDevelopmentHostCheck() {
        var refused = 0, accepted = 0
        for entry in Self.hostCandidates {
            let check = BasecampConfig.refusal(developmentHost: entry)
            let initRefusal = BasecampConfig.firstRefusal(developmentHosts: [entry], webOrigins: [])
            XCTAssertEqual(initRefusal, check.map { .developmentHost($0) }, entry)
            if check == nil { accepted += 1 } else { refused += 1 }
        }
        XCTAssertGreaterThanOrEqual(accepted, 4)
        XCTAssertGreaterThanOrEqual(refused, 15)
        let reasons = Set(Self.hostCandidates.compactMap { BasecampConfig.refusal(developmentHost: $0)?.reason })
        XCTAssertGreaterThanOrEqual(reasons.count, 7, "\(reasons)")
    }

    func testTheInitializersDecisionIsThePublicWebOriginCheck() {
        var refused = 0, accepted = 0
        for hosts in Self.hostLists {
            for entry in Self.originCandidates {
                let check = BasecampConfig.refusal(webOrigin: entry, developmentHosts: hosts)
                let initRefusal = BasecampConfig.firstRefusal(developmentHosts: hosts, webOrigins: [entry])
                XCTAssertEqual(initRefusal, check.map { .webOrigin($0) }, "\(entry) with \(hosts)")
                if check == nil { accepted += 1 } else { refused += 1 }
            }
        }
        XCTAssertGreaterThanOrEqual(accepted, 10)
        XCTAssertGreaterThanOrEqual(refused, 40)
        XCTAssertNotNil(BasecampConfig.refusal(webOrigin: "http://dev.example.test", developmentHosts: []))
        XCTAssertNil(BasecampConfig.refusal(webOrigin: "http://dev.example.test", developmentHosts: ["dev.example.test"]))
    }

    /// A host list with a malformed entry: the initializer refuses the host
    /// first, while the origin check ignores it and answers for the list the
    /// app builds once it drops that entry, which is what the initializer
    /// then judges the origin against.
    func testAnUnfilteredHostListAnswersForTheFilteredConfiguration() {
        let candidates: Set<String> = ["dev.example.test", "dev.example.test:3001", "*.example.test"]
        let filtered = candidates.filter { BasecampConfig.refusal(developmentHost: $0) == nil }
        XCTAssertEqual(filtered, ["dev.example.test"])
        XCTAssertNotNil(BasecampConfig.firstRefusal(developmentHosts: candidates, webOrigins: []))
        for entry in Self.originCandidates {
            XCTAssertEqual(
                BasecampConfig.firstRefusal(developmentHosts: filtered, webOrigins: [entry])?.refusal,
                BasecampConfig.refusal(webOrigin: entry, developmentHosts: candidates), entry)
        }
    }

    /// The trap messages are the ones the initializer has always written.
    func testTheTrapMessagesAreUnchanged() {
        XCTAssertEqual(
            BasecampConfig.firstRefusal(developmentHosts: ["a.test:1"], webOrigins: [])?.message,
            "developmentHTTPHosts entry \"a.test:1\" carries a port; any port is allowed for a listed host; give a bare host such as \"3.basecamp.10.0.1.1.nip.io\"")
        XCTAssertEqual(
            BasecampConfig.firstRefusal(developmentHosts: [], webOrigins: ["http://a.test"])?.message,
            "webOrigins entry refused: plain http is allowed only for localhost and development hosts; give an origin such as \"https://app.example.com\"")
        XCTAssertNil(BasecampConfig.firstRefusal(
            developmentHosts: ["Dev.Example.Test"], webOrigins: ["http://dev.example.test:3001", "https://app.example.test"]))
    }
}
