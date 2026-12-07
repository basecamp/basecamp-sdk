import Foundation
import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampExecutorConformance

/// SPEC §24 link siblings on the request executor seam (SPEC §13): a sibling
/// reaches the executor through the same primitive as its id-addressed method,
/// so the per-call options, the retry policy and the idempotency flag the
/// executor is handed are the operation's; only the URL differs. A refused
/// link never reaches the executor, and the link's path as written does.
final class LinkExecutorTests: XCTestCase {
    private let account = "999999999"
    private var api: String { "https://3.basecampapi.com/\(account)" }

    /// A header and a typed option, the shape an app's cache layer reads.
    private var options: RequestOptions {
        tracedOptions.with(Basecamp.CachePolicy.Key.self, .networkOnly)
    }

    /// The two requests differ only in their URL.
    private func assertSameExceptURL(
        _ byID: ExecutorRequest, _ byLink: ExecutorRequest, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertEqual(byLink.method, byID.method, file: file, line: line)
        XCTAssertEqual(byLink.operation.operation, byID.operation.operation, file: file, line: line)
        XCTAssertEqual(byLink.operation.service, byID.operation.service, file: file, line: line)
        XCTAssertEqual(byLink.headers, byID.headers, file: file, line: line)
        XCTAssertEqual(byLink.idempotent, byID.idempotent, file: file, line: line)
        XCTAssertEqual(byLink.retryPolicy.maxAttempts, byID.retryPolicy.maxAttempts, file: file, line: line)
        XCTAssertEqual(byLink.retryPolicy.retryOn, byID.retryPolicy.retryOn, file: file, line: line)
        XCTAssertEqual(byLink.requestOptions.headers, byID.requestOptions.headers, file: file, line: line)
        // The cache policy obeys the GET-only rule (SPEC §13) the same way on
        // both: kept on a GET, back to `.default` on any other method.
        let expected: Basecamp.CachePolicy = byID.method == "GET" ? .networkOnly : .default
        XCTAssertEqual(byID.requestOptions[Basecamp.CachePolicy.Key.self], expected, file: file, line: line)
        XCTAssertEqual(byLink.requestOptions[Basecamp.CachePolicy.Key.self], expected, file: file, line: line)
        XCTAssertEqual(try byLink.body?.readAll(), try byID.body?.readAll(), file: file, line: line)
    }

    func testAGetSiblingHandsTheExecutorItsOperationsRequestWithTheCallersOptions() async throws {
        let executor = TestExecutor(status: 200, body: Data(#"{"bookmarked":true}"#.utf8))
        let client = try makeExecutorClient(executor).forAccount(account)
        let link = BookmarkLink("\(api)/my/bookmarks/BAh7--0a1b2c.json")

        _ = try await client.bookmarks.getBookmark(recordingId: 42, requestOptions: options)
        let status = try await client.bookmarks.getBookmarkByLink(link, requestOptions: options)

        XCTAssertTrue(status.bookmarked)
        XCTAssertEqual(executor.count, 2)
        XCTAssertTrue(allTraced(executor.requests))
        assertSameExceptURL(executor.requests[0], executor.requests[1])
        XCTAssertEqual(executor.requests[1].url.absoluteString, link.url)
        XCTAssertEqual(executor.requests[1].operation.operation, "GetBookmark")
    }

    func testAVoidSiblingCarriesTheOptionsToTheExecutor() async throws {
        let executor = TestExecutor(status: 204)
        let client = try makeExecutorClient(executor).forAccount(account)
        let link = TodoCompletionLink("\(api)/todos/456/completion.json")

        try await client.todos.complete(todoId: 456, requestOptions: options)
        try await client.todos.completeByLink(link, requestOptions: options)

        XCTAssertEqual(executor.count, 2)
        XCTAssertTrue(allTraced(executor.requests))
        assertSameExceptURL(executor.requests[0], executor.requests[1])
        XCTAssertEqual(executor.requests[1].method, "POST")
        XCTAssertEqual(executor.requests[1].url.absoluteString, link.url)
    }

    func testASiblingWithABodyCarriesTheOptionsAndTheSameBody() async throws {
        let executor = TestExecutor(status: 204)
        let client = try makeExecutorClient(executor).forAccount(account)
        let link = BubbleUpLink("\(api)/buckets/5/recordings/42/bubble_up.json")
        let req = CreateBubbleUpRequest(at: "tomorrow")

        try await client.bubbleUps.createBubbleUp(recordingId: 42, req: req, requestOptions: options)
        try await client.bubbleUps.createBubbleUpByLink(link, req: req, requestOptions: options)

        XCTAssertEqual(executor.count, 2)
        XCTAssertTrue(allTraced(executor.requests))
        assertSameExceptURL(executor.requests[0], executor.requests[1])
        XCTAssertEqual(executor.requests[1].body?.contentType, "application/json")
        XCTAssertEqual(executor.requests[1].url.absoluteString, link.url)
    }

    func testOptionsTheSDKRefusesAreRefusedOnASiblingToo() async throws {
        // An app executor refuses `configure` before `execute` (SPEC §13);
        // a sibling is held to the same rule because it is the same call.
        let executor = TestExecutor(status: 204)
        let client = try makeExecutorClient(executor).forAccount(account)
        let configured = RequestOptions { _ in }
        do {
            try await client.todos.completeByLink(
                TodoCompletionLink("\(api)/todos/456/completion.json"), requestOptions: configured)
            XCTFail("expected configure to be refused under an app executor")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("expected .usage, got \(error)") }
        }
        XCTAssertEqual(executor.count, 0)
    }

    func testARefusedLinkReachesTheExecutorZeroTimes() async throws {
        let executor = TestExecutor(status: 204)
        let hooks = LinkSpyHooks()
        let client = try makeExecutorClient(executor, hooks: hooks).forAccount(account)

        let refused: [() async throws -> Void] = [
            // Another origin, another account, the wrong kind's suffix.
            { try await client.bookmarks.deleteBookmarkByLink(
                BookmarkLink("https://evil.example.com/\(self.account)/my/bookmarks/x.json"), requestOptions: self.options) },
            { try await client.bookmarks.deleteBookmarkByLink(
                BookmarkLink("https://3.basecampapi.com/1234/my/bookmarks/x.json"), requestOptions: self.options) },
            { try await client.myNotifications.markReadableReadByLink(
                UnreadLink("\(self.api)/my/bookmarks/x.json"), requestOptions: self.options) },
            // An encoded slash outside the sgid (links.json), and one walking out of it.
            { try await client.todos.completeByLink(
                TodoCompletionLink("\(self.api)/todos/1%2F2/completion.json"), requestOptions: self.options) },
            { try await client.bookmarks.deleteBookmarkByLink(
                BookmarkLink("\(self.api)/my/bookmarks/..%2F..%2F1234%2Fx.json"), requestOptions: self.options) },
            // A body-carrying sibling and a decoding one.
            { try await client.bubbleUps.createBubbleUpByLink(
                BubbleUpLink("\(self.api)/buckets/5/recordings/42/bubble_up.json?x=1"),
                req: CreateBubbleUpRequest(at: "tomorrow"), requestOptions: self.options) },
            { _ = try await client.bookmarks.getBookmarkByLink(
                BookmarkLink("/\(self.account)/my/bookmarks/x.json"), requestOptions: self.options) },
        ]
        for (index, call) in refused.enumerated() {
            do {
                try await call()
                XCTFail("expected link \(index) to be refused")
            } catch let error as BasecampError {
                guard case .usage = error else { return XCTFail("link \(index): expected .usage, got \(error)") }
            }
        }
        XCTAssertEqual(executor.count, 0)
        XCTAssertEqual(hooks.operationStarts.count, 0)
        XCTAssertEqual(hooks.requestURLs.count, 0)
    }

    func testAnSgidsEncodedSlashReachesTheExecutorByteForByte() async throws {
        let executor = TestExecutor(status: 200)
        let client = try makeExecutorClient(executor).forAccount(account)
        let path = "/\(account)/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
        let link = UnreadLink("https://3.basecampapi.com" + path)

        try await client.myNotifications.markReadableReadByLink(link, requestOptions: options)

        let request = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(executor.count, 1)
        XCTAssertEqual(request.url.absoluteString, link.url)
        XCTAssertEqual(URLComponents(url: request.url, resolvingAgainstBaseURL: false)?.percentEncodedPath, path)
    }

    func testTheDefaultExecutorPutsTheLinksPathOnTheWireAsWritten() async throws {
        let server = try LoopbackServer { _ in .respond(status: 200, headers: [], body: Data()) }
        defer { server.stop() }
        let client = BasecampClient(
            accessToken: "token", userAgent: "test-suite",
            config: BasecampConfig(baseURL: server.baseURL, enableRetry: false)
        ).forAccount(account)
        let path = "/\(account)/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"

        try await client.myNotifications.markReadableReadByLink(
            UnreadLink(server.baseURL + path), requestOptions: options)

        let received = server.requests
        XCTAssertEqual(received.count, 1)
        XCTAssertEqual(received.first?.method, "DELETE")
        XCTAssertEqual(received.first?.target, path)
        XCTAssertEqual(received.first?.header("X-Trace"), "trace-1")
    }
}
