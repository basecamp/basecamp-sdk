import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §24 "Server-Provided Links": the shared validator, the generated link
/// siblings, and the typed accessors on models.
final class LinkValidationTests: XCTestCase {
    private let api = "https://3.basecampapi.com"

    private func validate(
        _ link: String, suffix: String = "my/bookmarks/*", base: String = "https://3.basecampapi.com",
        account: String = "999"
    ) throws -> String {
        try validateLink(link, kind: "Test", pathSuffix: suffix, baseURL: base, accountId: account, webOrigins: [])
    }

    private func assertRefused(
        _ link: String, suffix: String = "my/bookmarks/*", base: String = "https://3.basecampapi.com",
        account: String = "999", file: StaticString = #filePath, line: UInt = #line
    ) {
        do {
            let url = try validate(link, suffix: suffix, base: base, account: account)
            XCTFail("expected a usage error, got \(url)", file: file, line: line)
        } catch let error as BasecampError {
            guard case .usage = error else {
                return XCTFail("expected .usage, got \(error)", file: file, line: line)
            }
        } catch {
            XCTFail("expected BasecampError, got \(error)", file: file, line: line)
        }
    }

    func testAValidLinkIsReturnedVerbatim() throws {
        let link = "\(api)/999/my/bookmarks/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json"
        XCTAssertEqual(try validate(link), link)
    }

    func testARelativeLinkIsRefused() {
        assertRefused("/999/my/bookmarks/abc.json")
        assertRefused("my/bookmarks/abc.json")
        assertRefused("")
        assertRefused("not a url")
        assertRefused("mailto:someone@example.com")
    }

    func testAnotherOriginIsRefused() {
        assertRefused("https://evil.example.com/999/my/bookmarks/abc.json")
        assertRefused("https://3.basecampapi.com.evil.com/999/my/bookmarks/abc.json")
        assertRefused("https://3.basecampapi.com@evil.com/999/my/bookmarks/abc.json")
        assertRefused("https://3.basecampapi.com:8443/999/my/bookmarks/abc.json")
    }

    func testAnHTTPDowngradeIsRefused() {
        assertRefused("http://3.basecampapi.com/999/my/bookmarks/abc.json")
    }

    func testUserinfoIsRefused() {
        assertRefused("https://user:pass@3.basecampapi.com/999/my/bookmarks/abc.json")
        assertRefused("https://user@3.basecampapi.com/999/my/bookmarks/abc.json")
        assertRefused("https://@3.basecampapi.com/999/my/bookmarks/abc.json")
    }

    func testAQueryIsRefused() {
        assertRefused("\(api)/999/my/bookmarks/abc.json?source=app")
        assertRefused("\(api)/999/my/bookmarks/abc.json?")
        assertRefused("https://3.basecamp.com/999/my/bookmarks/abc?x=1")
    }

    func testAFragmentIsRefused() {
        assertRefused("\(api)/999/my/bookmarks/abc.json#top")
        assertRefused("\(api)/999/my/bookmarks/abc.json#")
        assertRefused("\(api)/999/my/bookmarks/abc#.json")
    }

    func testABackslashIsRefused() {
        assertRefused("\(api)/999/my/bookmarks/a\\b.json")
        assertRefused("\(api)/999\\..\\1234/my/bookmarks/abc.json")
    }

    func testAnotherAccountIsRefused() {
        assertRefused("\(api)/1234/my/bookmarks/abc.json")
        assertRefused("\(api)/9999/my/bookmarks/abc.json")
        assertRefused("\(api)/99/my/bookmarks/abc.json")
        assertRefused("\(api)/my/bookmarks/abc.json")
    }

    func testTheWrongSuffixIsRefused() {
        assertRefused("\(api)/999/my/unreads/abc.json")
        assertRefused("\(api)/999/my/bookmarks")
        assertRefused("\(api)/999/my/bookmarks/abc/extra")
        assertRefused("\(api)/999/todos/1/completion.json", suffix: "subtasks/*/completion")
        assertRefused("\(api)/999/buckets/5/stars/", suffix: "stars")
    }

    func testAStarMatchesExactlyOneNonEmptySegment() throws {
        let suffix = "todos/*/completion"
        XCTAssertNoThrow(try validate("\(api)/999/todos/456/completion.json", suffix: suffix))
        XCTAssertNoThrow(try validate("\(api)/999/buckets/5/todos/456/completion", suffix: suffix))
        assertRefused("\(api)/999/todos/completion.json", suffix: suffix)
        assertRefused("\(api)/999/todos//completion.json", suffix: suffix)
        assertRefused("\(api)/999/todos/4/5/completion.json", suffix: suffix)
        XCTAssertNoThrow(try validate("\(api)/999/my/bookmarks/BAh7--a1b2"))
        // The account segment is never consumed by the suffix.
        assertRefused("\(api)/999/completion", suffix: "*/completion")
        assertRefused("\(api)/999", suffix: "*")
    }

    func testALoneJSONLastSegmentMatchesNothing() {
        assertRefused("\(api)/999/my/bookmarks/.json")
        assertRefused("\(api)/999/buckets/5/.json", suffix: "stars")
        // At any position: `*` never matches `.json` alone.
        assertRefused("\(api)/999/todos/.json/completion.json", suffix: "todos/*/completion")
    }

    func testJSONIsOptionalOnTheLastSegmentOnly() throws {
        let suffix = "todos/*/completion"
        XCTAssertNoThrow(try validate("\(api)/999/todos/1/completion", suffix: suffix))
        XCTAssertNoThrow(try validate("\(api)/999/todos/1/completion.json", suffix: suffix))
        XCTAssertNoThrow(try validate("\(api)/999/buckets/5/recordings/42/subscription", suffix: "subscription"))
        XCTAssertNoThrow(try validate("\(api)/999/buckets/5/recordings/42/subscription.json", suffix: "subscription"))
        assertRefused("\(api)/999/todos.json/1/completion", suffix: suffix)
        assertRefused("\(api)/999/todos/1/completion.xml", suffix: suffix)
        assertRefused("\(api)/999/todos/1/completion.json.json", suffix: suffix)
    }

    func testDotSegmentsInAnySpellingAreRefused() {
        for dots in ["..", ".", "%2e%2e", "%2E%2E", ".%2E", "%2e.", "%2e"] {
            assertRefused("\(api)/999/my/bookmarks/\(dots)")
        }
        assertRefused("\(api)/999/todos/../x/../todos/1/completion", suffix: "todos/*/completion")
        assertRefused("\(api)/999/../1234/my/bookmarks/abc.json")
        // Not a dot segment: dots inside a name are fine.
        XCTAssertNoThrow(try validate("\(api)/999/my/bookmarks/a..b.json"))
    }

    func testEmptySegmentsAreRefused() {
        assertRefused("\(api)/999/my/bookmarks/abc/")
        assertRefused("\(api)//999/my/bookmarks/abc")
        assertRefused("\(api)/999/my//bookmarks/abc")
    }

    func testAnEncodedSlashInAnSgidIsAcceptedUnchanged() throws {
        let unread = "\(api)/999/my/unreads/AB%2Fcd%2Bef--12.json"
        XCTAssertEqual(try validate(unread, suffix: "my/unreads/*"), unread)
        let bookmark = "\(api)/999/my/bookmarks/AB%2fcd--12"
        XCTAssertEqual(try validate(bookmark), bookmark)
        let bookmarkJSON = "\(api)/999/my/bookmarks/AB%2Fcd--1.json"
        XCTAssertEqual(try validate(bookmarkJSON), bookmarkJSON)
    }

    func testAnEncodedSlashInAMidSuffixWildcardIsRefused() {
        assertRefused("\(api)/999/todos/1%2F2/completion.json", suffix: "todos/*/completion")
        assertRefused("\(api)/999/subtasks/1%2f2/completion", suffix: "subtasks/*/completion")
    }

    func testNoPartBetweenEncodedSlashesInAnSgidIsEmptyOrADotSegment() {
        assertRefused("\(api)/999/my/bookmarks/..%2F..%2F1234%2Fx.json")
        assertRefused("\(api)/999/my/bookmarks/a%2F%2e%2E%2Fb.json")
        assertRefused("\(api)/999/my/bookmarks/a%2F.%2Fb")
        assertRefused("\(api)/999/my/bookmarks/a%2F%2Fb")
        assertRefused("\(api)/999/my/bookmarks/%2Fab")
        assertRefused("\(api)/999/my/bookmarks/ab%2F")
        assertRefused("\(api)/999/my/bookmarks/ab%2F.json")
    }

    func testOnlyOneJSONExtensionComesOffBeforeTheWildcardMatches() throws {
        assertRefused("\(api)/999/my/bookmarks/.json.json")
        assertRefused("\(api)/999/my/unreads/.json.json", suffix: "my/unreads/*")
        let doubled = "\(api)/999/my/bookmarks/ab.json.json"
        XCTAssertEqual(try validate(doubled), doubled)
    }

    func testCharactersAParserWouldRepairAreRefused() {
        let link = "\(api)/999/my/bookmarks/abc.json"
        for spelled in [
            " \(link)", "\(link) ", "\t\(link)", "\(link)\n", "\(link)\r\n", "\(link)\u{0}",
            "\(api)/999/my/bookmarks/a b.json", "\(api)/999/my/book\tmarks/abc.json",
            "\(api)/999/my/bookmarks/a\u{7F}b.json", "\(api)/999/my/bookmarks/caf\u{E9}.json",
            "\(api)/999/my/bookmarks/\u{FF0E}\u{FF0E}.json", "\(api)/999/my/bookmarks/a\u{1}b",
        ] {
            assertRefused(spelled)
        }
    }

    func testAPercentNotFollowedByTwoHexDigitsIsRefused() {
        assertRefused("\(api)/999/my/bookmarks/a%zzb.json")
        assertRefused("\(api)/999/my/bookmarks/a%2.json")
        assertRefused("\(api)/999/my/bookmarks/ab%")
        assertRefused("\(api)/999/my/bookmarks/a%%41.json")
    }

    func testABackslashBeforeThePathIsRefused() {
        assertRefused("https://3.basecampapi.com\\1234/999/my/bookmarks/abc.json")
        assertRefused("https:\\\\3.basecampapi.com/999/my/bookmarks/abc.json")
    }

    func testAPortThatIsNotPlainDigitsIsRefused() throws {
        assertRefused("https://3.basecampapi.com:+443/999/my/bookmarks/abc.json")
        assertRefused("https://3.basecampapi.com:-443/999/my/bookmarks/abc.json")
        assertRefused("https://3.basecampapi.com:/999/my/bookmarks/abc.json")
        assertRefused("https://3.basecampapi.com:0/999/my/bookmarks/abc.json")
        assertRefused("https://3.basecampapi.com:4 43/999/my/bookmarks/abc.json")
        // A default port written out is the same origin, sent as configured.
        XCTAssertEqual(
            try validate("https://3.basecampapi.com:443/999/my/bookmarks/abc.json"),
            "https://3.basecampapi.com/999/my/bookmarks/abc.json")
    }

    func testTheRequestGoesToTheConfiguredOriginWithThePathAsWritten() throws {
        XCTAssertEqual(
            try validate("HTTPS://3.BasecampAPI.COM/999/my/bookmarks/AB%2fcd--1.json"),
            "https://3.basecampapi.com/999/my/bookmarks/AB%2fcd--1.json")
        XCTAssertEqual(
            try validate("http://LOCALHOST:3000/999/buckets/5/stars.json", suffix: "stars", base: "http://localhost:3000"),
            "http://localhost:3000/999/buckets/5/stars.json")
    }

    func testARefusalNamesNoUserinfoQueryOrFragment() {
        for link in [
            "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
            "https://s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
            "\(api)/999/my/bookmarks/x.json?token=s3cr3t",
            "\(api)/999/my/bookmarks/x.json#s3cr3t",
            "\(api)/1234/my/bookmarks/x.json?token=s3cr3t",
            "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/a b.json",
            "https://evil.example.com/999/my/bookmarks/x.json?sig=s3cr3t",
        ] {
            do {
                _ = try validate(link)
                XCTFail("expected \(link) to be refused")
            } catch {
                XCTAssertFalse(String(reflecting: error).contains("s3cr3t"), "\(error)")
                XCTAssertFalse(error.localizedDescription.contains("s3cr3t"), error.localizedDescription)
            }
        }
    }

    func testAnEncodedSlashOutsideTheWildcardSegmentIsRefused() {
        assertRefused("\(api)/999/buckets/5%2F6/recordings/42/subscription", suffix: "subscription")
        assertRefused("\(api)/999/buckets/5%2f6/recordings/42/subscription", suffix: "subscription")
        assertRefused("\(api)/999%2F1/my/bookmarks/x")
        assertRefused("\(api)/999/my%2Fbookmarks/x")
        assertRefused("\(api)/999/my/bookmarks%2F/x")
        assertRefused("\(api)/999/todos/1/completion%2F.json", suffix: "todos/*/completion")
        assertRefused("\(api)/999/buckets/5/recordings/42/subscription%2Fx", suffix: "subscription")
    }

    func testAnEncodedBackslashIsRefusedInEitherCase() {
        assertRefused("\(api)/999/my/bookmarks/AB%5Ccd")
        assertRefused("\(api)/999/my/bookmarks/a%5cb.json")
        assertRefused("\(api)/999/buckets/5%5C6/recordings/42/subscription", suffix: "subscription")
    }

    func testAnEncodedSlashCannotSmuggleInAnotherAccount() {
        // An encoded slash cannot smuggle in another account: the first
        // segment as written is then not the account id.
        assertRefused("\(api)/999%2F..%2F1234/my/bookmarks/abc.json")
        assertRefused("\(api)/1234%2F..%2F999/my/bookmarks/abc.json")
    }

    func testAnAppHostLinkIsMovedToTheAPIOrigin() throws {
        let link = "https://3.basecamp.com/999/buckets/5/recordings/42/subscription"
        XCTAssertEqual(
            try validate(link, suffix: "subscription"),
            "https://3.basecampapi.com/999/buckets/5/recordings/42/subscription")
        XCTAssertEqual(
            try validate("https://3.BASECAMP.com:443/999/my/bookmarks/BAh7%3D%3D--a1"),
            "https://3.basecampapi.com/999/my/bookmarks/BAh7%3D%3D--a1")
        for host in ["app.basecamp.com", "api.basecamp.com"] {
            XCTAssertEqual(
                try validate("https://\(host)/999/my/bookmarks/abc.json"),
                "https://3.basecampapi.com/999/my/bookmarks/abc.json")
        }
        assertRefused("https://3.basecamp.com/999/my/bookmarks/..")
    }

    func testOnlyTheOriginsTheBaseURLImpliesAreRewritten() {
        assertRefused("https://app.basecamp.com:8443/999/my/bookmarks/abc.json")
        assertRefused("https://app.basecamp.com./999/my/bookmarks/abc.json")
        assertRefused("https://evil.basecamp.com/999/my/bookmarks/abc.json")
        assertRefused("https://4.basecamp.com/999/my/bookmarks/abc.json")
        assertRefused("http://3.basecamp.com/999/my/bookmarks/abc.json")
        assertRefused("https://basecamp.com/999/my/bookmarks/abc.json")
        // The rewrite does not excuse the account or suffix checks.
        assertRefused("https://3.basecamp.com/1234/my/bookmarks/abc.json")
        assertRefused("https://3.basecamp.com/999/my/unreads/abc.json")
    }

    func testALocalhostBaseHasNoAppOrigin() throws {
        let base = "http://localhost:3000"
        XCTAssertNoThrow(try validate("http://localhost:3000/999/buckets/5/stars.json", suffix: "stars", base: base))
        assertRefused("https://3.basecamp.com/999/buckets/5/stars.json", suffix: "stars", base: base)
        assertRefused("http://localhost:4000/999/buckets/5/stars.json", suffix: "stars", base: base)
    }
}

final class LinkSiblingTests: XCTestCase {
    private let account = "999999999"
    private var api: String { "https://3.basecampapi.com/\(account)" }

    private func sent(_ transport: MockTransport) -> URLRequest { transport.lastRequest!.request }

    private func bodyJSON(_ request: URLRequest) throws -> [String: String] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: String])
    }

    func testBookmarkGetSendsTheLinkVerbatimAndDecodes() async throws {
        let transport = MockTransport(statusCode: 200, data: Data(#"{"bookmarked":true}"#.utf8))
        let hooks = LinkSpyHooks()
        let accountClient = makeTestAccountClient(transport: transport, hooks: hooks)
        let link = BookmarkLink("\(api)/my/bookmarks/BAh7--0a1b2c.json")

        let status = try await accountClient.bookmarks.getBookmarkByLink(link)

        XCTAssertTrue(status.bookmarked)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(sent(transport).httpMethod, "GET")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
        XCTAssertEqual(sent(transport).value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
        XCTAssertEqual(hooks.operationStarts.map(\.operation), ["GetBookmark"])
        XCTAssertEqual(hooks.operationStarts.first?.service, "Bookmarks")
        XCTAssertEqual(hooks.operationEnds.map(\.operation), ["GetBookmark"])
        XCTAssertEqual(hooks.requestURLs, [link.url])
    }

    func testBookmarkPutAndDelete() async throws {
        let transport = MockTransport(statusCode: 204)
        let accountClient = makeTestAccountClient(transport: transport)
        let link = BookmarkLink("\(api)/my/bookmarks/BAh7--0a1b2c")

        try await accountClient.bookmarks.bookmarkReadableByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "PUT")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
        XCTAssertNil(sent(transport).httpBody)

        try await accountClient.bookmarks.deleteBookmarkByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "DELETE")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
    }

    func testAnIdempotentOperationRetriesAt503ToTheSameLink() async throws {
        let counter = LinkCounter()
        let transport = MockTransport { request in
            let attempt = counter.increment()
            let status = attempt == 1 ? 503 : 200
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: attempt == 1 ? ["Retry-After": "0"] : [:])!
            return (attempt == 1 ? Data() : Data(#"{"bookmarked":false}"#.utf8), response)
        }
        let hooks = LinkSpyHooks()
        let accountClient = makeTestAccountClient(transport: transport, enableRetry: true, hooks: hooks)
        let link = BookmarkLink("\(api)/my/bookmarks/sgid.json")

        let status = try await accountClient.bookmarks.getBookmarkByLink(link)

        XCTAssertFalse(status.bookmarked)
        XCTAssertEqual(transport.requests.map { $0.request.url?.absoluteString }, [link.url, link.url])
        XCTAssertEqual(hooks.operationStarts.map(\.operation), ["GetBookmark"])
        XCTAssertEqual(hooks.retryCount, 1)
    }

    func testUnreadPostAndDelete() async throws {
        let transport = MockTransport(statusCode: 200)
        let accountClient = makeTestAccountClient(transport: transport)
        let link = UnreadLink("\(api)/my/unreads/BAh7--9f8e.json")

        try await accountClient.myNotifications.markReadableUnreadByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "POST")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)

        try await accountClient.myNotifications.markReadableReadByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "DELETE")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
    }

    func testBubbleUpGetOnARecordingLinkSendsItVerbatimAndDecodes() async throws {
        let transport = MockTransport(statusCode: 200, data: Data(#"{"bubbled":true,"bubble_up_at":null}"#.utf8))
        let hooks = LinkSpyHooks()
        let accountClient = makeTestAccountClient(transport: transport, hooks: hooks)
        let link = BubbleUpLink("\(api)/buckets/5/recordings/42/bubble_up.json")

        let status = try await accountClient.bubbleUps.getBubbleUpByLink(link)

        XCTAssertTrue(status.bubbled)
        XCTAssertNil(status.bubbleUpAt)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(sent(transport).httpMethod, "GET")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
        XCTAssertEqual(hooks.operationStarts.map(\.operation), ["GetBubbleUp"])
        XCTAssertEqual(hooks.operationStarts.first?.service, "BubbleUps")
        XCTAssertEqual(hooks.operationEnds.map(\.operation), ["GetBubbleUp"])
        XCTAssertEqual(hooks.requestURLs, [link.url])
    }

    func testBubbleUpPostsTheOperationBody() async throws {
        let transport = MockTransport(statusCode: 204)
        let hooks = LinkSpyHooks()
        let accountClient = makeTestAccountClient(transport: transport, hooks: hooks)
        let link = BubbleUpLink("\(api)/my/readings/77/bubble_up.json")

        try await accountClient.bubbleUps.createBubbleUpByLink(link, req: CreateBubbleUpRequest(at: "tomorrow"))

        XCTAssertEqual(sent(transport).httpMethod, "POST")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
        XCTAssertEqual(try bodyJSON(sent(transport)), ["at": "tomorrow"])
        XCTAssertEqual(hooks.operationStarts.map(\.operation), ["CreateBubbleUp"])

        try await accountClient.bubbleUps.deleteBubbleUpByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "DELETE")
    }

    func testStarPostAndDelete() async throws {
        let transport = MockTransport(statusCode: 204)
        let accountClient = makeTestAccountClient(transport: transport)
        let link = StarLink("\(api)/buckets/5/stars.json")

        try await accountClient.projects.starBucketByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "POST")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)

        try await accountClient.projects.unstarBucketByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "DELETE")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
    }

    func testSubscriptionUpdateSendsTheBodyAndDecodes() async throws {
        let link = SubscriptionLink("\(api)/buckets/5/recordings/42/subscription.json")
        let body = #"{"count":1,"subscribed":true,"url":"\#(link.url)"}"#
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8))
        let accountClient = makeTestAccountClient(transport: transport)

        let subscription = try await accountClient.subscriptions.updateByLink(
            link, req: UpdateSubscriptionRequest(subscriptions: [1], unsubscriptions: [2]))

        XCTAssertEqual(sent(transport).httpMethod, "PUT")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
        let sentBody = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(sent(transport).httpBody)) as? [String: [Int]])
        XCTAssertEqual(sentBody, ["subscriptions": [1], "unsubscriptions": [2]])
        // The model's own link reads back as the typed value.
        XCTAssertEqual(subscription.subscriptionLink, link)
    }

    func testSubscriptionGetSubscribeAndUnsubscribe() async throws {
        let link = SubscriptionLink("\(api)/buckets/5/recordings/42/subscription")
        let body = #"{"count":0,"subscribed":false,"url":"\#(link.url)"}"#
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8))
        let accountClient = makeTestAccountClient(transport: transport)

        _ = try await accountClient.subscriptions.getByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "GET")
        _ = try await accountClient.subscriptions.subscribeByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "POST")
        try await accountClient.subscriptions.unsubscribeByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "DELETE")
        XCTAssertEqual(Set(transport.requests.map { $0.request.url?.absoluteString }), [link.url])
    }

    func testAnEncodedSlashIsSentAsWrittenNotDecodedOrDoubleEncoded() async throws {
        let transport = MockTransport(statusCode: 200)
        let accountClient = makeTestAccountClient(transport: transport)
        let link = UnreadLink("\(api)/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json")

        try await accountClient.myNotifications.markReadableReadByLink(link)

        let url = try XCTUnwrap(sent(transport).url)
        XCTAssertEqual(
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath,
            "/\(account)/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json")
        XCTAssertEqual(url.absoluteString, link.url)
    }

    func testAnAppHostLinkIsSentToTheAPIHost() async throws {
        let transport = MockTransport(statusCode: 204)
        let accountClient = makeTestAccountClient(transport: transport)
        let link = SubscriptionLink("https://3.basecamp.com/\(account)/buckets/5/recordings/42/subscription")

        try await accountClient.subscriptions.unsubscribeByLink(link)

        XCTAssertEqual(
            sent(transport).url?.absoluteString,
            "https://3.basecampapi.com/\(account)/buckets/5/recordings/42/subscription")
    }

    func testTodoCompletionAndItsErrorMapping() async throws {
        let transport = MockTransport(statusCode: 204)
        let accountClient = makeTestAccountClient(transport: transport)
        let link = TodoCompletionLink("\(api)/todos/456/completion.json")

        try await accountClient.todos.completeByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "POST")
        XCTAssertEqual(sent(transport).url?.absoluteString, link.url)
        try await accountClient.todos.uncompleteByLink(link)
        XCTAssertEqual(sent(transport).httpMethod, "DELETE")

        let missing = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        do {
            try await makeTestAccountClient(transport: missing).todos.completeByLink(link)
            XCTFail("expected not found")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("expected .notFound, got \(error)") }
        }
    }

    func testSubtaskCompletion() async throws {
        let transport = MockTransport(statusCode: 204)
        let hooks = LinkSpyHooks()
        let accountClient = makeTestAccountClient(transport: transport, hooks: hooks)
        let link = SubtaskCompletionLink("\(api)/subtasks/9/completion.json")

        try await accountClient.subtasks.completeByLink(link)
        try await accountClient.subtasks.uncompleteByLink(link)

        XCTAssertEqual(transport.requests.map { $0.request.httpMethod }, ["POST", "DELETE"])
        XCTAssertEqual(hooks.operationStarts.map(\.operation), ["CompleteSubtask", "UncompleteSubtask"])
    }

    func testARefusedLinkSendsNothingAndFiresNoHook() async throws {
        let transport = MockTransport(statusCode: 204)
        let hooks = LinkSpyHooks()
        let accountClient = makeTestAccountClient(transport: transport, hooks: hooks)

        let refused: [UnreadLink] = [
            UnreadLink("\(api)/my/bookmarks/sgid.json"),
            UnreadLink("https://3.basecampapi.com/1234/my/unreads/sgid.json"),
            UnreadLink("https://evil.example.com/\(account)/my/unreads/sgid.json"),
            UnreadLink("/\(account)/my/unreads/sgid.json"),
        ]
        for link in refused {
            do {
                try await accountClient.myNotifications.markReadableReadByLink(link)
                XCTFail("expected \(link) to be refused")
            } catch let error as BasecampError {
                guard case .usage = error else { return XCTFail("expected .usage, got \(error)") }
            }
        }
        XCTAssertEqual(transport.requests.count, 0)
        XCTAssertEqual(hooks.operationStarts.count, 0)
        XCTAssertEqual(hooks.requestURLs.count, 0)
    }

    func testARefusalThroughALinkMethodCarriesNoSecret() async throws {
        let transport = MockTransport(statusCode: 204)
        let hooks = LinkSpyHooks()
        let accountClient = makeTestAccountClient(transport: transport, hooks: hooks)

        for url in [
            "https://user:s3cr3t@3.basecampapi.com/\(account)/my/bookmarks/x.json",
            "\(api)/my/bookmarks/x.json?token=s3cr3t",
        ] {
            do {
                try await accountClient.bookmarks.deleteBookmarkByLink(BookmarkLink(url))
                XCTFail("expected \(url) to be refused")
            } catch {
                guard case BasecampError.usage(let message, let hint) = error else {
                    return XCTFail("expected .usage, got \(error)")
                }
                // The whole error, every case payload and any underlying cause included.
                var chain: [Any] = [error]
                var cursor: Any = error
                while let next = Mirror(reflecting: cursor).children.first(where: { $0.value is Error })?.value {
                    chain.append(next)
                    cursor = next
                }
                for part in chain.map({ String(reflecting: $0) }) + [message, hint ?? "", error.localizedDescription] {
                    XCTAssertFalse(part.contains("s3cr3t"), part)
                }
            }
        }
        XCTAssertEqual(transport.requests.count, 0)
        XCTAssertEqual(hooks.operationStarts.count, 0)
        XCTAssertEqual(hooks.requestURLs.count, 0)
    }
}

final class LinkValueTests: XCTestCase {
    func testALinkValueEncodesAsTheBareString() throws {
        let link = BookmarkLink("https://3.basecampapi.com/1/my/bookmarks/x.json")
        let data = try JSONEncoder().encode(link)
        XCTAssertEqual(String(decoding: data, as: UTF8.self), #""https:\/\/3.basecampapi.com\/1\/my\/bookmarks\/x.json""#)
        XCTAssertEqual(try JSONDecoder().decode(BookmarkLink.self, from: data), link)
        XCTAssertEqual(link.description, link.url)
        XCTAssertEqual(BookmarkLink.kind, "Bookmark")
        XCTAssertEqual(BookmarkLink.pathSuffix, "my/bookmarks/*")
    }

    func testModelsKeepTheirStringsAndGainTypedAccessors() throws {
        let json = #"""
        {"id": 1, "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z",
         "section": "inbox", "unread_count": 0, "readable_sgid": "s", "readable_identifier": "r", "title": "T", "type": "Message", "icon_type": "message", "bucket_name": "B", "app_url": "https://3.basecamp.com/1", "subscribed": true, "creator": {"id": 1, "name": "P"},
         "bookmark_url": "https://3.basecampapi.com/1/my/bookmarks/s.json",
         "unread_url": "https://3.basecampapi.com/1/my/unreads/s.json",
         "bubble_up_url": "https://3.basecampapi.com/1/my/readings/7/bubble_up.json",
         "subscription_url": "https://3.basecampapi.com/1/buckets/2/recordings/3/subscription.json"}
        """#
        let notification = try BaseService.decoder.decode(Basecamp.BasecampNotification.self, from: Data(json.utf8))
        XCTAssertEqual(notification.unreadUrl, "https://3.basecampapi.com/1/my/unreads/s.json")
        XCTAssertEqual(notification.unreadLink, UnreadLink("https://3.basecampapi.com/1/my/unreads/s.json"))
        XCTAssertEqual(notification.bookmarkLink.url, notification.bookmarkUrl)
        XCTAssertEqual(notification.bubbleUpLink?.url, notification.bubbleUpUrl)
        XCTAssertEqual(notification.subscriptionLink?.url, notification.subscriptionUrl)

        let bare = try BaseService.decoder.decode(
            Basecamp.BasecampNotification.self,
            from: Data(#"""
            {"id":1,"created_at":"2026-01-01T00:00:00Z","updated_at":"2026-01-01T00:00:00Z",
             "section": "inbox", "unread_count": 0, "readable_sgid": "s", "readable_identifier": "r", "title": "T", "type": "Message", "icon_type": "message", "bucket_name": "B", "app_url": "https://3.basecamp.com/1", "unread_url": "https://3.basecampapi.com/1/my/unreads/s.json", "bookmark_url": "https://3.basecampapi.com/1/my/bookmarks/s.json", "subscribed": true, "creator": {"id": 1, "name": "P"}}
            """#.utf8))
        XCTAssertNil(bare.bubbleUpLink)
        XCTAssertNil(bare.subscriptionLink)
        // Accessors are computed: they never reach the wire.
        let encoded = String(decoding: try BaseService.encoder.encode(bare), as: UTF8.self)
        XCTAssertFalse(encoded.contains("link"), encoded)
    }

    func testARequiredMemberGivesANonOptionalAccessor() {
        let subscription = Subscription(count: 0, subscribed: false, url: "https://3.basecampapi.com/1/buckets/2/recordings/3/subscription.json")
        let link: SubscriptionLink = subscription.subscriptionLink
        XCTAssertEqual(link.url, subscription.url)
    }
}

// MARK: - Support

private final class LinkCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func increment() -> Int { lock.withLock { value += 1; return value } }
}

final class LinkSpyHooks: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var starts: [OperationInfo] = []
    private var ends: [OperationInfo] = []
    private var urls: [String] = []
    private var retries = 0

    var operationStarts: [OperationInfo] { lock.withLock { starts } }
    var operationEnds: [OperationInfo] { lock.withLock { ends } }
    var requestURLs: [String] { lock.withLock { urls } }
    var retryCount: Int { lock.withLock { retries } }

    func onOperationStart(_ info: OperationInfo) { lock.withLock { starts.append(info) } }
    func onOperationEnd(_ info: OperationInfo, result: OperationResult) { lock.withLock { ends.append(info) } }
    func onRequestStart(_ info: RequestInfo) { lock.withLock { urls.append(info.url) } }
    func onRequestEnd(_ info: RequestInfo, result: RequestResult) {}
    func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) {
        lock.withLock { retries += 1 }
    }
}
