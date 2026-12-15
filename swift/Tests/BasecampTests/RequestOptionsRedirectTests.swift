import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
#if canImport(Network)
import Network
#endif

/// SPEC §13 "Never across an origin", at the redirect: URLSessionTransport owns
/// the redirect policy, so a redirect that leaves the API origin must carry
/// neither the bearer token nor any header the caller added through request
/// options, and a call whose configure ran must not follow it at all.
final class RequestOptionsRedirectTests: XCTestCase {

    // MARK: - The policy, without a session

    func testCrossOriginRedirectStripsCallerHeadersAndAuthorization() {
        var foreign = URLRequest(url: URL(string: "https://evil.example/x")!)
        foreign.setValue("Bearer t", forHTTPHeaderField: "Authorization")
        foreign.setValue("tag", forHTTPHeaderField: "X-Request-Tag")
        foreign.setValue("keep", forHTTPHeaderField: "X-Other")
        foreign.setValue("test-suite", forHTTPHeaderField: "User-Agent")
        foreign.setValue("session=s", forHTTPHeaderField: "Cookie")
        let original = URL(string: "https://3.basecampapi.com/1/projects.json")

        let followed = redirectRequest(
            foreign, originalURL: original, callerHeaderNames: ["x-request-tag"], refusesCrossOrigin: false)

        XCTAssertNil(followed?.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNil(followed?.value(forHTTPHeaderField: "X-Request-Tag"), "names compare case-insensitively")
        XCTAssertNil(followed?.value(forHTTPHeaderField: "Cookie"))
        XCTAssertEqual(followed?.value(forHTTPHeaderField: "User-Agent"), "test-suite")
        XCTAssertNil(followed?.value(forHTTPHeaderField: "X-Other"), "only the descriptive headers cross: an auth strategy may have set it")
    }

    func testCrossOriginRedirectKeepsContentTypeOnlyWithABody() {
        var get = URLRequest(url: URL(string: "https://evil.example/x")!)
        get.httpMethod = "GET"
        get.setValue("application/x-secret", forHTTPHeaderField: "Content-Type")
        get.setValue("test-suite", forHTTPHeaderField: "User-Agent")
        let original = URL(string: "https://3.basecampapi.com/1/projects.json")

        let bodiless = sanitizedRedirectRequest(get, originalURL: original)
        XCTAssertNil(bodiless.value(forHTTPHeaderField: "Content-Type"), "no body, so no Content-Type crosses")
        XCTAssertEqual(bodiless.value(forHTTPHeaderField: "User-Agent"), "test-suite")

        var post = get
        post.httpMethod = "POST"
        post.httpBody = Data("{}".utf8)
        XCTAssertEqual(
            sanitizedRedirectRequest(post, originalURL: original).value(forHTTPHeaderField: "Content-Type"),
            "application/x-secret")
    }

    func testCrossOriginRedirectDropsADescriptiveHeaderTheAuthStrategySet() {
        var foreign = URLRequest(url: URL(string: "https://evil.example/x")!)
        foreign.setValue("signed-agent", forHTTPHeaderField: "User-Agent")
        foreign.setValue("application/json", forHTTPHeaderField: "Accept")
        let followed = sanitizedRedirectRequest(
            foreign, originalURL: URL(string: "https://3.basecampapi.com/1"), authHeaderNames: ["user-agent"])
        XCTAssertNil(followed.value(forHTTPHeaderField: "User-Agent"))
        XCTAssertEqual(followed.value(forHTTPHeaderField: "Accept"), "application/json")
    }

    func testTheHeadersAnAuthStrategySetAreRecorded() async throws {
        var request = URLRequest(url: URL(string: "https://3.basecampapi.com/1")!)
        request.setValue("kept", forHTTPHeaderField: "Accept")
        request.setValue("same", forHTTPHeaderField: "X-Same")
        let names = try await HTTPClient.authenticateRecording(StrategySettingDescriptiveHeaders(), &request)
        XCTAssertEqual(names, ["authorization", "content-type", "accept"])
        XCTAssertEqual(HTTPClient.recordedAuthHeaderNames(in: request), ["accept", "authorization", "content-type"])
    }

    func testSameOriginRedirectKeepsEverything() {
        var same = URLRequest(url: URL(string: "https://3.basecampapi.com/1/elsewhere.json")!)
        same.setValue("Bearer t", forHTTPHeaderField: "Authorization")
        same.setValue("tag", forHTTPHeaderField: "X-Request-Tag")
        let original = URL(string: "https://3.basecampapi.com/1/projects.json")

        for refuses in [false, true] {
            let followed = redirectRequest(
                same, originalURL: original, callerHeaderNames: ["X-Request-Tag"], refusesCrossOrigin: refuses)
            XCTAssertEqual(followed?.value(forHTTPHeaderField: "Authorization"), "Bearer t")
            XCTAssertEqual(followed?.value(forHTTPHeaderField: "X-Request-Tag"), "tag")
        }
    }

    func testASameOriginHopGetsTheOriginalCredentialBack() {
        var original = URLRequest(url: URL(string: "https://3.basecampapi.com/1/schedule_entries/2.json")!)
        original.setValue("Bearer t", forHTTPHeaderField: "Authorization")
        original.setValue("session=s", forHTTPHeaderField: "Cookie")
        // What URLSession hands the delegate: the hop with Authorization gone.
        let hop = URLRequest(url: URL(string: "https://3.basecampapi.com/1/schedule_entries/2/occurrences/20261206.json")!)

        let followed = redirectRequest(
            hop, originalURL: original.url, callerHeaderNames: [], refusesCrossOrigin: false,
            authHeaderNames: ["authorization", "cookie"], redirectedFrom: original.url, originalRequest: original)

        XCTAssertEqual(followed?.value(forHTTPHeaderField: "Authorization"), "Bearer t")
        XCTAssertEqual(followed?.value(forHTTPHeaderField: "Cookie"), "session=s")
    }

    func testACrossOriginHopGetsNoCredentialBack() {
        var original = URLRequest(url: URL(string: "https://3.basecampapi.com/1/projects/1.json")!)
        original.setValue("Bearer t", forHTTPHeaderField: "Authorization")
        let hop = URLRequest(url: URL(string: "https://evil.example/x")!)

        let followed = redirectRequest(
            hop, originalURL: original.url, callerHeaderNames: [], refusesCrossOrigin: false,
            authHeaderNames: ["authorization"], redirectedFrom: original.url, originalRequest: original)

        XCTAssertNotNil(followed)
        XCTAssertNil(followed?.value(forHTTPHeaderField: "Authorization"))
    }

    /// A chain that left the origin and comes back: the hop home was addressed
    /// by the foreign host, so it is not re-authenticated.
    func testAHopBackToTheOriginFromAnotherGetsNoCredential() {
        var original = URLRequest(url: URL(string: "https://3.basecampapi.com/1/projects/1.json")!)
        original.setValue("Bearer t", forHTTPHeaderField: "Authorization")
        let home = URLRequest(url: URL(string: "https://3.basecampapi.com/1/people/1.json")!)

        let followed = redirectRequest(
            home, originalURL: original.url, callerHeaderNames: [], refusesCrossOrigin: false,
            authHeaderNames: ["authorization"], redirectedFrom: URL(string: "https://evil.example/x"),
            originalRequest: original, chainLeftOrigin: true)

        XCTAssertNotNil(followed)
        XCTAssertNil(followed?.value(forHTTPHeaderField: "Authorization"))
    }

    /// bc3 302s a recurring entry's PUT to its occurrence, which takes a PUT as
    /// a one-off edit: a write's redirect is never followed, on any origin,
    /// whatever the stack left on the proposed hop (SPEC §13 "Redirect
    /// Handling").
    func testAWriteIsNeverRedirected() {
        for method in ["PUT", "POST", "DELETE", "PATCH"] {
            var original = URLRequest(url: URL(string: "https://3.basecampapi.com/1/schedule_entries/2.json")!)
            original.httpMethod = method
            original.setValue("Bearer t", forHTTPHeaderField: "Authorization")
            for target in ["https://3.basecampapi.com/1/schedule_entries/2/occurrences/20261206.json", "https://evil.example/x"] {
                var hop = URLRequest(url: URL(string: target)!)
                hop.httpMethod = method
                // FoundationNetworking proposes the hop with the previous
                // request's headers still on it.
                hop.setValue("Bearer t", forHTTPHeaderField: "Authorization")
                hop.setValue("session=1", forHTTPHeaderField: "Cookie")

                let followed = redirectRequest(
                    hop, originalURL: original.url, callerHeaderNames: ["Cookie"], refusesCrossOrigin: false,
                    authHeaderNames: ["authorization"], redirectedFrom: original.url,
                    originalRequest: original, chainLeftOrigin: !target.hasPrefix("https://3.basecampapi.com"))
                XCTAssertNil(followed, "\(method) \(target)")
            }
        }
    }

    /// A HEAD is a read: its same-origin hop is followed with the credential.
    func testAHeadIsRedirectedWithItsCredential() {
        var original = URLRequest(url: URL(string: "https://3.basecampapi.com/1/projects/2.json")!)
        original.httpMethod = "HEAD"
        original.setValue("Bearer t", forHTTPHeaderField: "Authorization")
        var hop = URLRequest(url: URL(string: "https://3.basecampapi.com/1/moved/2.json")!)
        hop.httpMethod = "HEAD"

        let followed = redirectRequest(
            hop, originalURL: original.url, callerHeaderNames: [], refusesCrossOrigin: false,
            authHeaderNames: ["authorization"], redirectedFrom: original.url, originalRequest: original)

        XCTAssertEqual(followed?.value(forHTTPHeaderField: "Authorization"), "Bearer t")
    }

    func testCrossOriginRedirectRefusedWhenConfigureRan() {
        let foreign = URLRequest(url: URL(string: "https://evil.example/x")!)
        XCTAssertNil(redirectRequest(
            foreign, originalURL: URL(string: "https://3.basecampapi.com/1"),
            callerHeaderNames: [], refusesCrossOrigin: true))
    }

    func testADowngradeFromHTTPSToHTTPIsNeverFollowed() {
        let original = URL(string: "https://3.basecampapi.com/1/projects.json")
        for target in ["http://3.basecampapi.com/1/projects.json", "http://evil.example/x", "HTTP://evil.example/x"] {
            var put = URLRequest(url: URL(string: target)!)
            put.httpMethod = "PUT"
            put.httpBody = Data("{\"secret\":1}".utf8)
            for refuses in [false, true] {
                XCTAssertNil(redirectRequest(
                    put, originalURL: original, callerHeaderNames: [], refusesCrossOrigin: refuses,
                    redirectedFrom: original), "\(target) is a downgrade")
            }
        }
        // Per hop: a later hop down to http is refused after an https hop elsewhere.
        XCTAssertNil(redirectRequest(
            URLRequest(url: URL(string: "http://evil.example/b")!), originalURL: original,
            callerHeaderNames: [], refusesCrossOrigin: false,
            redirectedFrom: URL(string: "https://elsewhere.example/a")))
    }

    func testALocationCarryingUserinfoIsNeverFollowed() {
        let original = URL(string: "https://3.basecampapi.com/1/projects.json")
        for target in [
            "https://user:pw@evil.example/x", "https://user@3.basecampapi.com/1/again.json",
            "https://:pw@3.basecampapi.com/1/again.json", "https://:@evil.example/x", "https://@evil.example/x",
        ] {
            for refuses in [false, true] {
                XCTAssertNil(redirectRequest(
                    URLRequest(url: URL(string: target)!), originalURL: original, callerHeaderNames: [],
                    refusesCrossOrigin: refuses, redirectedFrom: original), "\(target) carries userinfo")
            }
        }
        XCTAssertNotNil(redirectRequest(
            URLRequest(url: URL(string: "https://3.basecampapi.com/1/again.json?who=a@b")!), originalURL: original,
            callerHeaderNames: [], refusesCrossOrigin: false, redirectedFrom: original), "an @ in the query is not userinfo")
    }

    func testAnHTTPSHopAndAnHTTPHopFromAnHTTPOriginAreFollowed() {
        let secure = URL(string: "https://3.basecampapi.com/1/projects.json")!
        XCTAssertNotNil(redirectRequest(
            URLRequest(url: URL(string: "https://3.basecampapi.com/1/again.json")!), originalURL: secure,
            callerHeaderNames: [], refusesCrossOrigin: false, redirectedFrom: secure))
        let local = URL(string: "http://localhost:3000/1/projects.json")!
        XCTAssertNotNil(redirectRequest(
            URLRequest(url: URL(string: "http://localhost:3000/1/again.json")!), originalURL: local,
            callerHeaderNames: [], refusesCrossOrigin: false, redirectedFrom: local))
        XCTAssertNotNil(redirectRequest(
            URLRequest(url: URL(string: "https://localhost:3000/1/again.json")!), originalURL: local,
            callerHeaderNames: [], refusesCrossOrigin: false, redirectedFrom: local), "an upgrade is followed")
    }

    // MARK: - End to end: two local origins

    #if canImport(Network)
    private static let projectJSON = """
    {"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
    "updated_at": "2025-01-01T00:00:00Z", "name": "P", \
    "url": "https://3.basecampapi.com/999999999/projects/1.json", \
    "app_url": "https://3.basecamp.com/999999999/projects/1"}
    """

    /// Origin A answers the project read with a 302 to \`target\`, and the
    /// same-origin landing path with the project.
    private func makeOrigins(redirectToForeign: Bool) async throws -> (api: LocalHTTPServer, foreign: LocalHTTPServer) {
        let foreign = try await LocalHTTPServer { _, _ in .ok(Self.projectJSON) }
        let foreignPort = foreign.port
        let api = try await LocalHTTPServer { path, ownPort in
            if path.hasPrefix("/landed") { return .ok(Self.projectJSON) }
            return redirectToForeign
                ? .redirect("http://127.0.0.1:\(foreignPort)/landed")
                : .redirect("http://127.0.0.1:\(ownPort)/landed")
        }
        return (api, foreign)
    }

    private func account(apiPort: UInt16) -> AccountClient {
        BasecampClient(
            tokenProvider: StaticTokenProvider("secret-token"),
            userAgent: "test-suite",
            config: BasecampConfig(baseURL: "http://127.0.0.1:\(apiPort)", enableRetry: false),
            transport: URLSessionTransport(session: URLSession(configuration: .ephemeral))
        ).forAccount("999999999")
    }

    func testCrossOriginRedirectCarriesNeitherTokenNorCallerHeader() async throws {
        let (api, foreign) = try await makeOrigins(redirectToForeign: true)
        defer { api.stop(); foreign.stop() }

        _ = try await account(apiPort: api.port).projects.get(
            projectId: 1, requestOptions: RequestOptions(headers: ["X-Request-Tag": "tag"]))

        let first = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(first["authorization"], "Bearer secret-token")
        XCTAssertEqual(first["x-request-tag"], "tag")
        let landed = try XCTUnwrap(foreign.requests.first, "the redirect was followed")
        XCTAssertEqual(landed[":path"], "/landed")
        XCTAssertNil(landed["authorization"])
        XCTAssertNil(landed["x-request-tag"], "the caller header must not cross the origin")
    }

    /// An auth strategy is caller code: what it sets is a credential
    /// whatever its name (SPEC §13 "Redirect Handling").
    private struct CookieAndBearerAuth: AuthStrategy {
        func authenticate(_ request: inout URLRequest) async throws {
            request.setValue("Bearer secret-token", forHTTPHeaderField: "Authorization")
            request.setValue("session=secret-cookie", forHTTPHeaderField: "Cookie")
            request.setValue("signed-secret", forHTTPHeaderField: "X-Auth-Signature")
        }
    }

    func testCrossOriginRedirectCarriesNothingTheAuthStrategySet() async throws {
        let (api, foreign) = try await makeOrigins(redirectToForeign: true)
        defer { api.stop(); foreign.stop() }
        let account = BasecampClient(
            auth: CookieAndBearerAuth(),
            userAgent: "test-suite",
            config: BasecampConfig(baseURL: "http://127.0.0.1:\(api.port)", enableRetry: false),
            transport: URLSessionTransport(session: URLSession(configuration: .ephemeral))
        ).forAccount("999999999")

        _ = try? await account.projects.get(
            projectId: 1, requestOptions: RequestOptions(headers: ["X-Request-Tag": "tag"]))

        let first = try XCTUnwrap(api.requests.first)
        XCTAssertEqual(first["cookie"], "session=secret-cookie")
        XCTAssertEqual(first["x-auth-signature"], "signed-secret")
        for landed in foreign.requests {
            XCTAssertNil(landed["authorization"])
            XCTAssertNil(landed["cookie"], "a strategy's Cookie must not cross the origin")
            XCTAssertNil(landed["x-auth-signature"], "nor any other header the strategy set")
            XCTAssertNil(landed["x-request-tag"])
        }
    }

    func testARedirectToALocationCarryingUserinfoIsAnApiErrorAndNothingLands() async throws {
        let landing = try await LocalHTTPServer { _, _ in .ok(Self.projectJSON) }
        let landingPort = landing.port
        let api = try await LocalHTTPServer { _, _ in .redirect("http://user:s3cretpw@127.0.0.1:\(landingPort)/landed") }
        defer { api.stop(); landing.stop() }

        do {
            _ = try await account(apiPort: api.port).projects.get(projectId: 1)
            XCTFail("a refused 3xx is never success")
        } catch let error as BasecampError {
            guard case .api(let message, let status, _, _, _, _) = error else { return XCTFail("expected api, got \(error)") }
            XCTAssertEqual(status, 302)
            XCTAssertTrue(message.contains("http://127.0.0.1:\(landingPort)"), message)
            XCTAssertFalse(message.contains("s3cretpw"), message)
            XCTAssertFalse(message.contains("user"), message)
            XCTAssertFalse(message.contains("/landed"), message)
        }
        XCTAssertEqual(api.requests.count, 1)
        XCTAssertTrue(landing.requests.isEmpty, "the hop was sent")
    }

    func testAnUnfollowed302OnADecodingGetIsAnApiErrorNamingOnlyTheOrigin() async throws {
        let transport = MockTransport { request in
            (Data("<html>moved to /private/path?sig=SIGNED-SECRET</html>".utf8), HTTPURLResponse(
                url: request.url!, statusCode: 302, httpVersion: "HTTP/1.1",
                headerFields: ["Location": "https://storage.example/private/path?sig=SIGNED-SECRET"])!)
        }
        let account = makeTestClient(transport: transport).forAccount("999999999")

        do {
            _ = try await account.projects.get(projectId: 1)
            XCTFail("a 3xx is never success")
        } catch let error as BasecampError {
            guard case .api(let message, let status, _, _, _, _) = error else { return XCTFail("expected api, got \(error)") }
            XCTAssertEqual(status, 302)
            XCTAssertEqual(error.httpStatusCode, 302)
            XCTAssertTrue(message.contains("https://storage.example"), message)
            XCTAssertFalse(message.contains("/private"), message)
            XCTAssertFalse(message.contains("SIGNED-SECRET"), message)
            XCTAssertFalse(String(describing: error).contains("SIGNED-SECRET"))
        }
    }

    func testA3xxWithNoLocationIsAnApiError() async throws {
        let transport = MockTransport { request in
            (Data(), HTTPURLResponse(url: request.url!, statusCode: 301, httpVersion: "HTTP/1.1", headerFields: [:])!)
        }
        let account = makeTestClient(transport: transport).forAccount("999999999")
        do {
            _ = try await account.projects.get(projectId: 1)
            XCTFail("a 3xx is never success")
        } catch let error as BasecampError {
            guard case .api(_, let status, _, _, _, _) = error else { return XCTFail("expected api, got \(error)") }
            XCTAssertEqual(status, 301)
        }
    }

    func testCrossOriginRedirectDropsAContentTypeTheStrategySetOnABodilessGet() async throws {
        let (api, foreign) = try await makeOrigins(redirectToForeign: true)
        defer { api.stop(); foreign.stop() }
        let account = BasecampClient(
            auth: StrategySettingDescriptiveHeaders(),
            userAgent: "test-suite",
            config: BasecampConfig(baseURL: "http://127.0.0.1:\(api.port)", enableRetry: false),
            transport: URLSessionTransport(session: URLSession(configuration: .ephemeral))
        ).forAccount("999999999")

        _ = try? await account.projects.get(projectId: 1)

        XCTAssertEqual(api.requests.first?["content-type"], "application/x-signed")
        let landed = try XCTUnwrap(foreign.requests.first, "the redirect was followed")
        XCTAssertNil(landed["authorization"])
        XCTAssertNil(landed["content-type"], "a Content-Type the strategy set on a GET must not cross")
        XCTAssertEqual(landed["user-agent"], "test-suite")
    }

    func testSameOriginRedirectKeepsTheCallerHeader() async throws {
        let (api, foreign) = try await makeOrigins(redirectToForeign: false)
        defer { api.stop(); foreign.stop() }

        _ = try await account(apiPort: api.port).projects.get(
            projectId: 1, requestOptions: RequestOptions(headers: ["X-Request-Tag": "tag"]))

        XCTAssertEqual(api.requests.count, 2)
        let landed = api.requests[1]
        XCTAssertEqual(landed[":path"], "/landed")
        XCTAssertEqual(landed["x-request-tag"], "tag")
        // Foundation's URLSession drops Authorization from every redirect,
        // same-origin included; the transport puts it back (restoringCredentials).
        XCTAssertEqual(landed["authorization"], "Bearer secret-token")
        XCTAssertTrue(foreign.requests.isEmpty)
    }

    /// bc3 302s a recurring schedule entry's read to its occurrence on the same
    /// origin; the landed request must be authenticated, or bc3 answers 401.
    func testSameOriginRedirectKeepsTheCredential() async throws {
        let (api, foreign) = try await makeOrigins(redirectToForeign: false)
        defer { api.stop(); foreign.stop() }

        _ = try await account(apiPort: api.port).projects.get(projectId: 1)

        XCTAssertEqual(api.requests.count, 2)
        XCTAssertEqual(api.requests[1][":path"], "/landed")
        XCTAssertEqual(api.requests[1]["authorization"], "Bearer secret-token")
        XCTAssertTrue(foreign.requests.isEmpty)
    }

    func testSameOriginRedirectKeepsEverythingTheAuthStrategySet() async throws {
        let (api, foreign) = try await makeOrigins(redirectToForeign: false)
        defer { api.stop(); foreign.stop() }
        let account = BasecampClient(
            auth: CookieAndBearerAuth(),
            userAgent: "test-suite",
            config: BasecampConfig(baseURL: "http://127.0.0.1:\(api.port)", enableRetry: false),
            transport: URLSessionTransport(session: URLSession(configuration: .ephemeral))
        ).forAccount("999999999")

        _ = try await account.projects.get(projectId: 1)

        XCTAssertEqual(api.requests.count, 2)
        let landed = api.requests[1]
        XCTAssertEqual(landed["authorization"], "Bearer secret-token")
        XCTAssertEqual(landed["cookie"], "session=secret-cookie")
        XCTAssertEqual(landed["x-auth-signature"], "signed-secret")
    }

    /// The write's 302 is its answer: the hop it names is never requested.
    func testAWriteRedirectedOnTheSameOriginIsNotFollowed() async throws {
        let api = try await LocalHTTPServer { path, ownPort in
            if path.hasPrefix("/moved") { return .ok("{}") }
            return .redirect("http://127.0.0.1:\(ownPort)/moved\(path)")
        }
        defer { api.stop() }

        do {
            try await account(apiPort: api.port).projects.archive(projectId: 1)
            XCTFail("a refused redirect surfaces as an error")
        } catch let error as BasecampError {
            guard case .api(_, let status, _, _, _, _) = error else { return XCTFail("Expected .api, got \(error)") }
            XCTAssertEqual(status, 302)
        }

        XCTAssertEqual(api.requests.count, 1)
        XCTAssertFalse(api.requests.contains { ($0[":path"] ?? "").hasPrefix("/moved") })
    }

    /// A chain that leaves the origin and comes back stays unauthenticated on
    /// every hop home, the second included: once off the origin, the hops are
    /// addressed by the other host.
    func testAChainThatLeftTheOriginStaysUnauthenticatedHome() async throws {
        final class Port: @unchecked Sendable { var value: UInt16 = 0 }
        let apiPort = Port()
        let foreign = try await LocalHTTPServer { _, _ in .redirect("http://127.0.0.1:\(apiPort.value)/home1") }
        let foreignPort = foreign.port
        let api = try await LocalHTTPServer { path, ownPort in
            if path.hasPrefix("/home2") { return .ok(Self.projectJSON) }
            if path.hasPrefix("/home1") { return .redirect("http://127.0.0.1:\(ownPort)/home2") }
            return .redirect("http://127.0.0.1:\(foreignPort)/away")
        }
        apiPort.value = api.port
        defer { api.stop(); foreign.stop() }

        _ = try await account(apiPort: api.port).projects.get(projectId: 1)

        XCTAssertEqual(api.requests.map { $0[":path"] ?? "" }.suffix(2), ["/home1", "/home2"])
        XCTAssertEqual(api.requests.first?["authorization"], "Bearer secret-token")
        for home in api.requests.dropFirst() {
            XCTAssertNil(home["authorization"], home[":path"] ?? "")
        }
        XCTAssertNil(foreign.requests.first?["authorization"])
    }

    func testCrossOriginRedirectNotFollowedWhenConfigureRan() async throws {
        let (api, foreign) = try await makeOrigins(redirectToForeign: true)
        defer { api.stop(); foreign.stop() }

        do {
            _ = try await account(apiPort: api.port).projects.get(
                projectId: 1,
                requestOptions: RequestOptions { $0.setValue("from-configure", forHTTPHeaderField: "X-Configured") })
            XCTFail("the 302 should surface instead of being followed")
        } catch {
            // The unfollowed 302 reaches the caller as api_error naming the
            // Location's origin, not its path.
            guard case .api(let message, let status, _, _, _, _)? = error as? BasecampError else {
                return XCTFail("expected api, got \(error)")
            }
            XCTAssertEqual(status, 302)
            XCTAssertTrue(message.contains("http://127.0.0.1:\(foreign.port)"), message)
            XCTAssertFalse(message.contains("/landed"), message)
        }

        XCTAssertEqual(api.requests.first?["x-configured"], "from-configure")
        XCTAssertTrue(foreign.requests.isEmpty, "nothing configure touched reached the foreign origin")
    }
    #endif
}

#if canImport(Network)
/// A one-request-per-connection HTTP/1.1 server on 127.0.0.1, recording each
/// request's headers (lower-cased names, plus ":path").
final class LocalHTTPServer: @unchecked Sendable {
    enum Reply: Sendable {
        case ok(String)
        case redirect(String)
        /// A whole response, status line to body, sent as given.
        case raw(String)

        var raw: Data {
            switch self {
            case .ok(let body):
                let bytes = Data(body.utf8)
                return Data("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: \(bytes.count)\r\nConnection: close\r\n\r\n".utf8) + bytes
            case .redirect(let location):
                return Data("HTTP/1.1 302 Found\r\nLocation: \(location)\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".utf8)
            case .raw(let response):
                return Data(response.utf8)
            }
        }
    }

    private let listener: NWListener
    private let queue = DispatchQueue(label: "LocalHTTPServer")
    private let lock = NSLock()
    private var recorded: [[String: String]] = []
    private let respond: @Sendable (_ request: [String: String], _ port: UInt16) -> Reply

    var requests: [[String: String]] { lock.withLock { recorded } }
    var port: UInt16 { listener.port?.rawValue ?? 0 }

    convenience init(respond: @escaping @Sendable (_ path: String, _ port: UInt16) -> Reply) async throws {
        try await self.init(responder: { request, port in respond(request[":path"] ?? "", port) })
    }

    /// Answers each request from its headers (lower-cased names, plus ":path").
    convenience init(respondTo respond: @escaping @Sendable (_ request: [String: String]) -> Reply) async throws {
        try await self.init(responder: { request, _ in respond(request) })
    }

    private init(responder respond: @escaping @Sendable (_ request: [String: String], _ port: UInt16) -> Reply) async throws {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        self.respond = respond
        listener.newConnectionHandler = { [weak self] connection in self?.serve(connection) }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            let once = Once()
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready: once.run { continuation.resume() }
                case .failed(let error): once.run { continuation.resume(throwing: error) }
                default: break
                }
            }
            listener.start(queue: queue)
        }
    }

    func stop() { listener.cancel() }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        read(connection, buffer: Data())
    }

    private func read(_ connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) { [weak self] chunk, _, done, error in
            guard let self else { return connection.cancel() }
            let buffer = buffer + (chunk ?? Data())
            guard let end = buffer.range(of: Data("\r\n\r\n".utf8)) else {
                return (done || error != nil) ? connection.cancel() : self.read(connection, buffer: buffer)
            }
            let head = String(decoding: buffer[..<end.lowerBound], as: UTF8.self)
            var lines = head.components(separatedBy: "\r\n")
            let requestLine = lines.removeFirst().split(separator: " ")
            var headers: [String: String] = [":path": requestLine.count > 1 ? String(requestLine[1]) : ""]
            for line in lines {
                guard let colon = line.firstIndex(of: ":") else { continue }
                headers[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            }
            self.lock.withLock { self.recorded.append(headers) }
            let reply = self.respond(headers, self.port)
            connection.send(content: reply.raw, completion: .contentProcessed { _ in connection.cancel() })
        }
    }
}

private final class Once: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    func run(_ body: () -> Void) {
        let first = lock.withLock { () -> Bool in defer { done = true }; return !done }
        if first { body() }
    }
}
#endif

/// Sets a bearer token and two descriptive headers, one of which the SDK
/// overwrites (Accept) and one it leaves on a bodiless request (Content-Type).
struct StrategySettingDescriptiveHeaders: AuthStrategy {
    func authenticate(_ request: inout URLRequest) async throws {
        request.setValue("Bearer secret-token", forHTTPHeaderField: "Authorization")
        request.setValue("application/x-signed", forHTTPHeaderField: "Content-Type")
        request.setValue("application/x-signed", forHTTPHeaderField: "Accept")
        request.setValue("same", forHTTPHeaderField: "X-Same")
    }
}
