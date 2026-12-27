import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §9 "Development Hosts": \`BasecampConfig.developmentHTTPHosts\` exempts
/// exactly the listed hosts from HTTPS, and from nothing else. Every
/// same-origin check still applies to them; localhost keeps its own carve-out.
private let devBase = "http://3.basecamp.10.0.1.1.nip.io:3001"
private let devHost = "3.basecamp.10.0.1.1.nip.io"
private let storageHost = "storage.3.basecamp.10.0.1.1.nip.io"

private func projectJSON(_ id: Int) -> [String: Any] {
    [
        "id": id, "status": "active", "name": "Project \(id)",
        "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z",
        "url": "https://3.basecampapi.com/999/projects/\(id).json",
        "app_url": "https://3.basecamp.com/999/projects/\(id)", "people": ["team": ["count": 0, "sample": [Any]()] as [String: Any]],
    ]
}

final class DevelopmentHostsTests: XCTestCase {
    final class ProbeService: BaseService, @unchecked Sendable {
        func get(_ path: String) async throws -> [String] {
            try await request(
                OperationInfo(service: "Probe", operation: "Get", resourceType: "probe", isMutation: false),
                method: "GET", path: path)
        }
    }

    private func client(
        base: String, hosts: Set<String>, transport: MockTransport
    ) -> BasecampClient {
        BasecampClient(
            tokenProvider: StaticTokenProvider("test-token"),
            userAgent: "test-suite",
            config: BasecampConfig(baseURL: base, enableRetry: false, developmentHTTPHosts: hosts),
            transport: transport)
    }

    private func assertUsage(
        _ body: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            try await body()
            XCTFail("expected usage", file: file, line: line)
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("expected usage, got \(error)", file: file, line: line) }
        } catch {
            XCTFail("expected BasecampError.usage, got \(error)", file: file, line: line)
        }
    }

    // MARK: - Base URL

    func testListedHTTPBaseConstructsAndSendsWithCredential() async throws {
        let transport = MockTransport { request in
            (try JSONSerialization.data(withJSONObject: []),
             HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!)
        }
        let account = client(base: devBase, hosts: [devHost], transport: transport).forAccount("999")
        _ = try await account.projects.list()
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(
            transport.requests[0].request.url?.absoluteString, "\(devBase)/999/projects.json")
        XCTAssertEqual(
            transport.requests[0].request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
    }

    func testBaseURLRefusalHonorsTheListExactly() {
        func refused(_ base: String, _ hosts: Set<String>) -> Bool {
            BasecampClient.baseURLRefusal(BasecampConfig(baseURL: base, developmentHTTPHosts: hosts)) != nil
        }
        // Listed: any port, any case on either side.
        XCTAssertFalse(refused(devBase, [devHost]))
        XCTAssertFalse(refused("http://3.basecamp.10.0.1.1.nip.io", [devHost]))
        XCTAssertFalse(refused("http://3.BaseCamp.10.0.1.1.NIP.io:9999", [devHost]))
        XCTAssertFalse(refused(devBase, ["3.BASECAMP.10.0.1.1.NIP.IO"]))
        XCTAssertFalse(refused("http://192.168.1.5:3001", ["192.168.1.5"]))
        // Unlisted, another host, a subdomain or a parent of a listed host.
        XCTAssertTrue(refused(devBase, []))
        XCTAssertTrue(refused("http://evil.example.com", [devHost]))
        XCTAssertTrue(refused("http://\(storageHost):3001", [devHost]))
        XCTAssertTrue(refused("http://10.0.1.1.nip.io:3001", [devHost]))
        // Parsed by the dialing parser: userinfo naming the listed host does not match.
        XCTAssertTrue(refused("http://\(devHost)@evil.example.com/", [devHost]))
        // HTTP(S)-only, like the localhost carve-out.
        XCTAssertTrue(refused("ws://\(devHost):3001", [devHost]))
        // Localhost unchanged.
        XCTAssertFalse(refused("http://localhost:3000", []))
        XCTAssertFalse(refused("https://3.basecampapi.com", []))
    }

    func testExecutorInitThrowsUsageForUnlistedHTTPBase() async {
        await assertUsage {
            _ = try BasecampClient(
                executor: DefaultExecutor(accessToken: "t", userAgent: "u"),
                userAgent: "test-suite",
                config: BasecampConfig(baseURL: "http://evil.example.com", developmentHTTPHosts: [devHost]))
        }
        await assertUsage {
            _ = try BasecampClient(
                executor: DefaultExecutor(accessToken: "t", userAgent: "u"),
                userAgent: "test-suite",
                config: BasecampConfig(baseURL: devBase))
        }
    }

    func testExecutorClientOnListedHTTPBaseSendsThroughDefaultExecutor() async throws {
        let transport = MockTransport { request in
            (try JSONSerialization.data(withJSONObject: []),
             HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!)
        }
        let config = BasecampConfig(baseURL: devBase, enableRetry: false, developmentHTTPHosts: [devHost])
        let executor = DefaultExecutor(
            accessToken: "test-token", userAgent: "test-suite", config: config, transport: transport)
        let account = try BasecampClient(executor: executor, userAgent: "test-suite", config: config)
            .forAccount("999")
        _ = try await account.projects.list()
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(
            transport.requests[0].request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
    }

    /// The default executor's attach-point guard reads its own config: an
    /// executor not configured with the host refuses to send credentials over
    /// plain HTTP to it, even under a client that lists it.
    func testDefaultExecutorWithoutTheHostRefusesPlainHTTP() async throws {
        let transport = MockTransport(statusCode: 200, data: Data("[]".utf8))
        let listed = BasecampConfig(baseURL: devBase, enableRetry: false, developmentHTTPHosts: [devHost])
        let executor = DefaultExecutor(
            accessToken: "test-token", userAgent: "test-suite",
            config: BasecampConfig(baseURL: devBase, enableRetry: false), transport: transport)
        let account = try BasecampClient(executor: executor, userAgent: "test-suite", config: listed)
            .forAccount("999")
        await assertUsage { _ = try await account.projects.list() }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    // MARK: - Entries

    func testMalformedEntriesAreRefused() {
        for entry in [
            "", "*", "*.nip.io", "http://\(devHost)", "\(devHost):3001", "\(devHost)/path",
            "user@\(devHost)", "\(devHost)?q", "\(devHost)#f", "[::1]", "::1", "a b", "\(devHost)\\x",
        ] {
            XCTAssertNotNil(BasecampConfig.refusal(developmentHost: entry), "accepted \"\(entry)\"")
        }
        for entry in [devHost, "3.BASECAMP.10.0.1.1.NIP.IO", "192.168.1.5", "dev.test"] {
            XCTAssertNil(BasecampConfig.refusal(developmentHost: entry), "refused \"\(entry)\"")
        }
    }

    /// The public check names the entry and why, for each class the
    /// initializer traps on (SPEC §9 "Development Hosts").
    func testThePublicCheckEchoesTheEntryAndAReason() {
        for entry in [
            "", "*.nip.io", "http://\(devHost)", "\(devHost):3001", "\(devHost)/path", "user@\(devHost)",
            "a b", "dév.test", "[::1]",
        ] {
            let refusal = BasecampConfig.refusal(developmentHost: entry)
            XCTAssertEqual(refusal?.entry, entry, "accepted \"\(entry)\"")
            XCTAssertFalse(refusal?.reason.isEmpty ?? true, entry)
            XCTAssertEqual(refusal?.description, "\"\(entry)\": \(refusal?.reason ?? "")")
        }
        XCTAssertEqual(
            BasecampConfig.refusal(developmentHost: "\(devHost):3001"),
            BasecampConfig.Refusal(entry: "\(devHost):3001", reason: "carries a port; any port is allowed for a listed host"))
        for entry in [devHost, "Dev.Example.Test", "localhost", "10.0.1.1"] {
            XCTAssertNil(BasecampConfig.refusal(developmentHost: entry), entry)
        }
    }

    func testEntriesAreStoredLowercased() {
        let config = BasecampConfig(developmentHTTPHosts: ["Dev.Test"])
        XCTAssertEqual(config.developmentHTTPHosts, ["dev.test"])
        XCTAssertEqual(config.withUserAgent("x").developmentHTTPHosts, ["dev.test"])
    }

    func testPermitsCleartext() {
        XCTAssertTrue(permitsCleartext("http://DEV.test:1/x", developmentHosts: ["dev.test"]))
        XCTAssertFalse(permitsCleartext("http://x.dev.test/x", developmentHosts: ["dev.test"]))
        XCTAssertFalse(permitsCleartext("ws://dev.test/x", developmentHosts: ["dev.test"]))
        XCTAssertFalse(permitsCleartext("http://dev.test@evil.test/", developmentHosts: ["dev.test"]))
        XCTAssertTrue(permitsCleartext("http://localhost:3000/x", developmentHosts: []))
    }

    // MARK: - Same-origin still applies

    func testAbsoluteURLToAnotherListedHostIsRefusedWithNoEgress() async {
        let transport = MockTransport(statusCode: 200, data: Data("[]".utf8))
        let account = client(base: devBase, hosts: [devHost, storageHost], transport: transport).forAccount("999")
        let svc = ProbeService(accountClient: account)
        await assertUsage { _ = try await svc.get("http://\(storageHost):3001/999/x.json") }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testSameOriginAbsoluteURLOnListedBaseIsSent() async throws {
        let transport = MockTransport(statusCode: 200, data: Data("[]".utf8))
        let account = client(base: devBase, hosts: [devHost], transport: transport).forAccount("999")
        _ = try await ProbeService(accountClient: account).get("\(devBase)/999/x.json")
        XCTAssertEqual(transport.requests.count, 1)
    }

    /// An https client listing a host gains nothing toward it: plain HTTP to
    /// a listed host is not its origin.
    func testHTTPSBaseRefusesAbsoluteHTTPToListedHost() async {
        let transport = MockTransport(statusCode: 200, data: Data("[]".utf8))
        let account = client(
            base: "https://3.basecampapi.com", hosts: [devHost], transport: transport).forAccount("999")
        await assertUsage { _ = try await ProbeService(accountClient: account).get("\(devBase)/999/x.json") }
        XCTAssertTrue(transport.requests.isEmpty)
    }

    func testLinkToAnotherListedHostIsNotFollowed() async throws {
        let transport = MockTransport { request in
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Link": "<http://\(storageHost):3001/999/projects.json?page=2>; rel=\"next\""])!
            return (try JSONSerialization.data(withJSONObject: [projectJSON(1)]), response)
        }
        let account = client(base: devBase, hosts: [devHost, storageHost], transport: transport).forAccount("999")
        do {
            let result = try await account.projects.list()
            XCTFail("a Link to another listed host must be refused, got \(result.count) items")
        } catch let error as BasecampError {
            guard case .api(let message, _, _, _, _, _) = error else { return XCTFail("got \(error)") }
            XCTAssertTrue(message.contains("different origin"), message)
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testHTTPSLinkDownToListedHTTPHostIsNotFollowed() async throws {
        let transport = MockTransport { request in
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Link": "<\(devBase)/999/projects.json?page=2>; rel=\"next\""])!
            return (try JSONSerialization.data(withJSONObject: [projectJSON(1)]), response)
        }
        let account = client(
            base: "https://3.basecampapi.com", hosts: [devHost], transport: transport).forAccount("999")
        do {
            _ = try await account.projects.list()
            XCTFail("a Link down to http must be refused")
        } catch let error as BasecampError {
            guard case .api = error else { return XCTFail("got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testRedirectDownToListedHTTPHostIsStillRefused() {
        let from = URL(string: "https://3.basecampapi.com/999/projects.json")!
        let to = URLRequest(url: URL(string: "\(devBase)/999/projects.json")!)
        XCTAssertNil(redirectRequest(
            to, originalURL: from, callerHeaderNames: [], refusesCrossOrigin: false, redirectedFrom: from))
    }

    // MARK: - Download

    func testDownloadHop2ToListedStorageHostCarriesNoCredential() async throws {
        let signed = "http://\(storageHost):3001/blob/abc?sig=s"
        let transport = MockTransport { request in
            let url = request.url!
            if url.host == storageHost {
                return (Data("file".utf8), HTTPURLResponse(
                    url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "text/plain"])!)
            }
            return (Data(), HTTPURLResponse(
                url: url, statusCode: 302, httpVersion: "HTTP/1.1", headerFields: ["Location": signed])!)
        }
        let account = client(base: devBase, hosts: [devHost, storageHost], transport: transport).forAccount("999")
        let result = try await account.downloadURL("\(devBase)/999/blobs/abc/download/f.txt")
        XCTAssertEqual(String(decoding: result.body, as: UTF8.self), "file")
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(transport.requests[0].request.url?.host, devHost)
        XCTAssertEqual(
            transport.requests[0].request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
        XCTAssertEqual(transport.requests[1].request.url?.absoluteString, signed)
        XCTAssertNil(transport.requests[1].request.value(forHTTPHeaderField: "Authorization"))
    }
}
