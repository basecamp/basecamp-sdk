import Foundation
import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC section 8, "Single-Page Reads": the page siblings of the
/// link-paginated operations, exercised through the projects sibling (bare
/// array) and the person-progress sibling (wrapped).
private let origin = "https://3.basecampapi.com"

private func projectJSON(_ id: Int) -> [String: Any] {
    ["id": id, "name": "Project \(id)", "status": "active",
     "app_url": "https://3.basecamp.com/1/projects/\(id)", "people": ["team": ["count": 0, "sample": [Any]()] as [String: Any]],
     "url": "https://3.basecampapi.com/1/projects/\(id).json",
     "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z"]
}

private func respond(
    _ request: URLRequest, _ body: Any, status: Int = 200, headers: [String: String] = [:]
) throws -> (Data, URLResponse) {
    let data = try JSONSerialization.data(withJSONObject: body)
    let response = HTTPURLResponse(
        url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
    return (data, response)
}

private func progressJSON(_ ids: [Int]) -> [String: Any] {
    [
        "person": ["id": 456, "name": "Jane Doe", "email_address": "jane@example.com"],
        "events": ids.map {
            ["id": $0, "action": "created", "target": "todo", "title": "Event \($0)",
             "created_at": "2026-01-01T00:00:00Z"] as [String: Any]
        },
    ]
}

/// A response that names no URL, so `nextPageURL` falls back to the URL the
/// page was requested at.
private final class URLlessResponse: HTTPURLResponse, @unchecked Sendable {
    override var url: URL? { nil }
}

final class PageReadTests: XCTestCase {
    private func assertUsage(
        _ body: () async throws -> Void, file: StaticString = #filePath, line: UInt = #line
    ) async {
        do {
            try await body()
            XCTFail("expected a usage error", file: file, line: line)
        } catch let error as BasecampError {
            guard case .usage = error else {
                return XCTFail("expected .usage, got \(error)", file: file, line: line)
            }
        } catch {
            XCTFail("expected BasecampError.usage, got \(error)", file: file, line: line)
        }
    }

    // MARK: - Bare array (projects)

    func testFirstPageReturnsItemsNextAndTotalCountInOneRequest() async throws {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1), projectJSON(2)], headers: [
                "Link": "</999999999/projects.json?page=2>; rel=\"next\"",
                "X-Total-Count": "75",
            ])
        }
        let account = makeTestAccountClient(transport: transport)

        let page = try await account.projects.listPage()

        XCTAssertEqual(transport.requests.count, 1, "a page read never follows the Link")
        XCTAssertEqual(page.items.map { $0.id }, [1, 2])
        XCTAssertEqual(page.count, 2, "Page is a collection over its items")
        XCTAssertEqual(page.next, "\(origin)/999999999/projects.json?page=2")
        XCTAssertTrue(page.hasNext)
        XCTAssertEqual(page.totalCount, 75)
        XCTAssertEqual(transport.requests[0].request.url?.path, "/999999999/projects.json")
    }

    func testFirstPageSendsTheFiltersAndPinnedPage() async throws {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.listPage(options: .init(status: "archived", page: 3))

        let query = transport.requests[0].request.url?.query ?? ""
        XCTAssertTrue(query.contains("status=archived"), query)
        XCTAssertTrue(query.contains("page=3"), query)
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testLastPageHasNoNextAndANilTotalCount() async throws {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        let page = try await account.projects.listPage()

        XCTAssertNil(page.next)
        XCTAssertFalse(page.hasNext)
        XCTAssertNil(page.totalCount, "absent X-Total-Count is nil, not ListMeta's 0")
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testFollowingAContinuationSendsExactlyOneRequestToThatURL() async throws {
        let continuation = "\(origin)/999999999/projects.json?page=2&status=archived"
        let transport = MockTransport { request in
            try respond(request, [projectJSON(3)])
        }
        let account = makeTestAccountClient(transport: transport)

        // Filters passed alongside a continuation are ignored: it carries its own query.
        let page = try await account.projects.listPage(
            options: .init(status: "active", page: 9), continuation: continuation)

        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(transport.requests[0].request.url?.absoluteString, continuation)
        XCTAssertEqual(transport.requests[0].request.httpMethod, "GET")
        XCTAssertEqual(
            transport.requests[0].request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
        XCTAssertEqual(page.items.map { $0.id }, [3])
        XCTAssertNil(page.next)
    }

    func testAContinuationRoundTripsAsAPlainString() async throws {
        let transport = MockTransport { request in
            if request.url!.query?.contains("page=2") == true {
                return try respond(request, [projectJSON(2)])
            }
            return try respond(request, [projectJSON(1)], headers: [
                "Link": "<\(origin)/999999999/projects.json?page=2>; rel=\"next\"",
            ])
        }
        let account = makeTestAccountClient(transport: transport)

        let first = try await account.projects.listPage()
        let persisted: String = try XCTUnwrap(first.next)
        let second = try await account.projects.listPage(continuation: String(persisted))

        XCTAssertEqual(second.items.map { $0.id }, [2])
        XCTAssertFalse(second.hasNext)
        XCTAssertEqual(transport.requests.count, 2)
    }

    func testEmptyContinuationReadsTheFirstPage() async throws {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.listPage(continuation: "")

        XCTAssertEqual(transport.requests[0].request.url?.path, "/999999999/projects.json")
    }

    func testCrossOriginNextLinkIsRefusedLikeTheWalk() async throws {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)], headers: [
                "Link": "<https://evil.example.com/999999999/projects.json?page=2>; rel=\"next\"",
            ])
        }
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.projects.listPage()
            XCTFail("a cross-origin Link must not become a continuation")
        } catch let error as BasecampError {
            guard case .api(let message, _, _, _, _, _) = error else {
                return XCTFail("expected the walk's .api refusal, got \(error)")
            }
            XCTAssertTrue(message.contains("different origin"), message)
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    /// SPEC section 8, step 2c: same origin, but another operation or account.
    func testAContinuationForAnotherPathIsRefusedBeforeAnyRequest() async {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        for continuation in [
            "\(origin)/999999999/people.json?page=2",
            "\(origin)/1/projects.json?page=2",
            "\(origin)/999999999/projects.json/x?page=2",
        ] {
            await assertUsage {
                _ = try await account.projects.listPage(continuation: continuation)
            }
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    /// A walk-required query parameter is needed only for the first page: a
    /// continuation carries the query (SPEC section 8, steps 1 and 2d).
    func testAContinuationNeedsNoWalkRequiredQueryArgument() async throws {
        let transport = MockTransport { request in
            try respond(request, [])
        }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.search.searchPage(continuation: "\(origin)/999999999/search.json?q=hello&page=2")
        XCTAssertEqual(transport.requests[0].request.url?.absoluteString, "\(origin)/999999999/search.json?q=hello&page=2")

        await assertUsage {
            _ = try await account.search.searchPage()
        }
        await assertUsage {
            _ = try await account.recordings.listPage(continuation: "")
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testCrossOriginContinuationIsRefusedBeforeAnyRequest() async {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        await assertUsage {
            _ = try await account.projects.listPage(
                continuation: "https://evil.example.com/999999999/projects.json?page=2")
        }
        // Another port on the same host is another origin.
        await assertUsage {
            _ = try await account.projects.listPage(
                continuation: "https://3.basecampapi.com:8443/999999999/projects.json?page=2")
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    /// Only the continuation check refuses this one: the transport's own guard
    /// waves any localhost URL through, so without that check the mock would
    /// answer and the read would succeed.
    func testAContinuationOnALocalhostOriginIsRefusedBeforeAnyRequest() async {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        await assertUsage {
            _ = try await account.projects.listPage(
                continuation: "http://localhost:1/999999999/projects.json?page=2")
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testAZeroOrNegativePageIsNotSent() async throws {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.listPage(options: .init(status: "archived", page: 0))
        _ = try await account.projects.listPage(options: .init(page: -1))

        XCTAssertEqual(transport.requests.count, 2)
        for recorded in transport.requests {
            let items = URLComponents(url: recorded.request.url!, resolvingAgainstBaseURL: false)?
                .queryItems ?? []
            XCTAssertFalse(items.contains { $0.name == "page" }, "\(items)")
        }
    }


    // MARK: - Walks (SPEC section 8: the walk's first request and its follows)

    /// A walk reads `page` as the sibling does: 0 or less pins nothing, so
    /// nothing is sent, and the walk's first request matches the sibling's.
    func testAWalkWithAZeroOrNegativePageSendsNoPageParam() async throws {
        let transport = MockTransport { request in
            request.url!.path.contains("progress")
                ? try respond(request, progressJSON([1]))
                : try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.list(options: .init(status: "archived", page: 0))
        _ = try await account.projects.list(options: .init(page: -1))
        _ = try await account.reports.personProgress(personId: 456, options: .init(page: 0))
        _ = try await account.reports.personProgress(personId: 456, options: .init(page: -1))

        XCTAssertEqual(transport.requests.count, 4)
        for recorded in transport.requests {
            let items = URLComponents(url: recorded.request.url!, resolvingAgainstBaseURL: false)?
                .queryItems ?? []
            XCTAssertFalse(items.contains { $0.name == "page" }, "\(recorded.request.url!)")
        }
    }

    func testAWalkWithAPositivePageStillSendsIt() async throws {
        let transport = MockTransport { request in try respond(request, [projectJSON(1)]) }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.projects.list(options: .init(page: 2))

        let items = URLComponents(url: transport.requests[0].request.url!, resolvingAgainstBaseURL: false)?
            .queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "page" }?.value, "2")
    }

    /// The walk resolves a relative next against the URL that answered: after
    /// a same-origin redirect it follows beside the redirect target.
    func testAWalkResolvesARelativeNextAgainstASameOriginRedirectTarget() async throws {
        let transport = MockTransport { request in
            if request.url!.query?.contains("page=2") == true {
                return try respond(request, [projectJSON(2)])
            }
            let response = HTTPURLResponse(
                url: URL(string: "\(origin)/999999999/moved/projects.json")!, statusCode: 200,
                httpVersion: "HTTP/1.1", headerFields: ["Link": "<projects.json?page=2>; rel=\"next\""])!
            return (try JSONSerialization.data(withJSONObject: [projectJSON(1)]), response)
        }
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.projects.list()

        XCTAssertEqual(result.map(\.id), [1, 2])
        XCTAssertEqual(transport.requests.count, 2)
        XCTAssertEqual(
            transport.requests[1].request.url?.absoluteString,
            "\(origin)/999999999/moved/projects.json?page=2")
    }

    /// The walk origin-checks against the URL it requested: a redirect to
    /// another origin cannot vouch for a Link on that origin.
    func testAWalkRefusesANextOnTheOriginARedirectLeftFor() async throws {
        let transport = MockTransport { request in
            let response = HTTPURLResponse(
                url: URL(string: "https://elsewhere.example.com/999999999/projects.json")!,
                statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Link": "</999999999/projects.json?page=2>; rel=\"next\""])!
            return (try JSONSerialization.data(withJSONObject: [projectJSON(1)]), response)
        }
        let account = makeTestAccountClient(transport: transport)

        do {
            let result = try await account.projects.list()
            XCTFail("a Link resolved onto the redirect's origin must be refused, got \(result.count) items")
        } catch let error as BasecampError {
            guard case .api(let message, _, _, _, _, _) = error else {
                return XCTFail("expected the walk's .api refusal, got \(error)")
            }
            XCTAssertTrue(message.contains("different origin"), message)
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    /// Conformance's "A walk refuses a foreign next link served after a
    /// same-origin redirect", under URLSession's follow. The Swift conformance
    /// transport hands the 302 back instead of following it, so there that case
    /// pins only the status path; this pins the post-redirect origin check.
    /// The transport followed a same-origin redirect (the response names the
    /// moved URL), and the moved page links to another origin: the walk must
    /// refuse the Link rather than follow it or stop quietly.
    func testAWalkRefusesAForeignNextAfterASameOriginRedirect() async throws {
        let transport = MockTransport { request in
            let response = HTTPURLResponse(
                url: URL(string: "\(origin)/999999999/moved/projects.json")!, statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: ["Link": "<https://elsewhere.example.com/999999999/projects.json?page=2>; rel=\"next\""])!
            return (try JSONSerialization.data(withJSONObject: [projectJSON(1)]), response)
        }
        let account = makeTestAccountClient(transport: transport)

        do {
            let result = try await account.projects.list()
            XCTFail("a foreign Link on a same-origin redirect target must be refused, got \(result.count) items")
        } catch let error as BasecampError {
            guard case .api(let message, _, _, _, _, _) = error else {
                return XCTFail("expected the walk's .api refusal, got \(error)")
            }
            XCTAssertTrue(message.contains("different origin"), message)
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    /// Each followed page's next is resolved against that page's own request
    /// (when the response names no URL), not the walk's first request.
    func testAWalkResolvesEachFollowedNextAgainstThatPagesRequest() async throws {
        let transport = MockTransport { request in
            let query = request.url!.query ?? ""
            if query.contains("page=3") {
                return try respond(request, [projectJSON(3)])
            }
            if query.contains("page=2") {
                let response = URLlessResponse(
                    url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                    headerFields: ["Link": "<projects.json?page=3>; rel=\"next\""])!
                return (try JSONSerialization.data(withJSONObject: [projectJSON(2)]), response)
            }
            return try respond(request, [projectJSON(1)], headers: [
                "Link": "<\(origin)/999999999/other/projects.json?page=2>; rel=\"next\"",
            ])
        }
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.projects.list()

        XCTAssertEqual(result.map(\.id), [1, 2, 3])
        XCTAssertEqual(
            transport.requests.last?.request.url?.absoluteString,
            "\(origin)/999999999/other/projects.json?page=3")
    }

    func testAWrappedWalkResolvesEachFollowedNextAgainstThatPagesRequest() async throws {
        let transport = MockTransport { request in
            let query = request.url!.query ?? ""
            if query.contains("page=3") {
                return try respond(request, progressJSON([3]))
            }
            if query.contains("page=2") {
                let response = URLlessResponse(
                    url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1",
                    headerFields: ["Link": "<456.json?page=3>; rel=\"next\""])!
                return (try JSONSerialization.data(withJSONObject: progressJSON([2])), response)
            }
            return try respond(request, progressJSON([1]), headers: [
                "Link": "<\(origin)/999999999/reports/other/456.json?page=2>; rel=\"next\"",
            ])
        }
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.reports.personProgress(personId: 456)

        XCTAssertEqual(result.events.map(\.title), ["Event 1", "Event 2", "Event 3"])
        XCTAssertEqual(
            transport.requests.last?.request.url?.absoluteString,
            "\(origin)/999999999/reports/other/456.json?page=3")
    }

    // MARK: - Redirects (step 5)

    /// `next` resolves against the URL that answered, not the one requested:
    /// a path-relative Link after a same-origin redirect lands beside the
    /// redirect target.
    func testNextResolvesAgainstTheURLThatAnsweredAfterARedirect() async throws {
        let transport = MockTransport { request in
            let answered = URL(string: "\(origin)/999999999/moved/projects.json")!
            let response = HTTPURLResponse(
                url: answered, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Link": "<projects.json?page=2>; rel=\"next\""])!
            return (try JSONSerialization.data(withJSONObject: [projectJSON(1)]), response)
        }
        let account = makeTestAccountClient(transport: transport)

        let page = try await account.projects.listPage()

        XCTAssertEqual(page.next, "\(origin)/999999999/moved/projects.json?page=2")
        XCTAssertEqual(transport.requests.count, 1)
    }

    /// The origin check is against the REQUEST URL: a response answered from
    /// another origin cannot vouch for a Link on that origin.
    func testNextIsOriginCheckedAgainstTheRequestNotTheAnsweringURL() async throws {
        let transport = MockTransport { request in
            let answered = URL(string: "https://elsewhere.example.com/999999999/projects.json")!
            let response = HTTPURLResponse(
                url: answered, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: ["Link": "</999999999/projects.json?page=2>; rel=\"next\""])!
            return (try JSONSerialization.data(withJSONObject: [projectJSON(1)]), response)
        }
        let account = makeTestAccountClient(transport: transport)

        do {
            let page = try await account.projects.listPage()
            XCTFail("a Link resolved onto the redirect's origin must be refused, got \(String(describing: page.next))")
        } catch let error as BasecampError {
            guard case .api(let message, _, _, _, _, _) = error else {
                return XCTFail("expected the walk's .api refusal, got \(error)")
            }
            XCTAssertTrue(message.contains("different origin"), message)
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testRelativeContinuationIsRefusedBeforeAnyRequest() async {
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport)

        await assertUsage {
            _ = try await account.projects.listPage(continuation: "/999999999/projects.json?page=2")
        }
        await assertUsage {
            _ = try await account.projects.listPage(continuation: "projects.json?page=2")
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testAPageReadReportsTheWalkingOperationToHooks() async throws {
        let hooks = OperationRecorder()
        let transport = MockTransport { request in
            try respond(request, [projectJSON(1)])
        }
        let account = makeTestAccountClient(transport: transport, hooks: hooks)

        _ = try await account.projects.listPage()

        XCTAssertEqual(hooks.started, ["ListProjects"])
        XCTAssertEqual(hooks.ended, ["ListProjects"])
    }

    func testAContinuationIsRetriedUnderTheOperationsPolicy() async throws {
        let attempts = Counter()
        let transport = MockTransport { request in
            if attempts.increment() == 1 {
                return try respond(request, ["error": "busy"], status: 503, headers: ["Retry-After": "0"])
            }
            return try respond(request, [projectJSON(2)])
        }
        let account = makeTestAccountClient(transport: transport, enableRetry: true)

        let page = try await account.projects.listPage(
            continuation: "\(origin)/999999999/projects.json?page=2")

        XCTAssertEqual(page.items.map { $0.id }, [2])
        XCTAssertEqual(transport.requests.count, 2, "one 503, one retry under the GET's policy")
    }

    func testAnHTTPErrorMapsLikeTheWalk() async {
        let transport = MockTransport { request in
            try respond(request, ["error": "not found"], status: 404)
        }
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.projects.listPage()
            XCTFail("expected a 404 to throw")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 404)
        } catch {
            XCTFail("expected BasecampError, got \(error)")
        }
    }

    // MARK: - Wrapped (person progress)

    func testWrappedFirstPageReturnsWrapperAndOnePageOfEvents() async throws {
        let transport = MockTransport { request in
            try respond(request, progressJSON([1, 2]), headers: [
                "Link": "</999999999/reports/users/progress/456.json?page=2>; rel=\"next\"",
                "X-Total-Count": "3",
            ])
        }
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.reports.personProgressPage(personId: 456)

        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(result.person.name, "Jane Doe")
        XCTAssertEqual(result.events.items.map(\.title), ["Event 1", "Event 2"])
        XCTAssertEqual(result.events.next, "\(origin)/999999999/reports/users/progress/456.json?page=2")
        XCTAssertTrue(result.events.hasNext)
        XCTAssertEqual(result.events.totalCount, 3)
    }

    func testWrappedLastPageAndContinuationFollow() async throws {
        let continuation = "\(origin)/999999999/reports/users/progress/456.json?page=2"
        let transport = MockTransport { request in
            try respond(request, progressJSON([3]))
        }
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.reports.personProgressPage(personId: 456, continuation: continuation)

        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(transport.requests[0].request.url?.absoluteString, continuation)
        XCTAssertEqual(result.events.items.map(\.title), ["Event 3"])
        XCTAssertNil(result.events.next)
        XCTAssertNil(result.events.totalCount)
    }

    func testWrappedCrossOriginLinkAndContinuationAreRefused() async {
        let transport = MockTransport { request in
            try respond(request, progressJSON([1]), headers: [
                "Link": "<https://evil.example.com/999999999/reports/users/progress/456.json?page=2>; rel=\"next\"",
            ])
        }
        let account = makeTestAccountClient(transport: transport)

        await assertUsage {
            _ = try await account.reports.personProgressPage(
                personId: 456, continuation: "https://evil.example.com/x.json?page=2")
        }
        await assertUsage {
            _ = try await account.reports.personProgressPage(
                personId: 456, continuation: "/999999999/reports/users/progress/456.json?page=2")
        }
        XCTAssertEqual(transport.requests.count, 0)

        do {
            _ = try await account.reports.personProgressPage(personId: 456)
            XCTFail("a cross-origin Link must not become a continuation")
        } catch let error as BasecampError {
            guard case .api = error else { return XCTFail("expected .api, got \(error)") }
        } catch {
            XCTFail("expected BasecampError, got \(error)")
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testWrappedMalformedWrapperIsADecodeFailureReportedToHooksAsFailed() async throws {
        let hooks = OperationRecorder()
        let transport = MockTransport { request in
            try respond(request, ["events": [] as [Any]])  // no person
        }
        let account = makeTestAccountClient(transport: transport, hooks: hooks)

        do {
            _ = try await account.reports.personProgressPage(personId: 456)
            XCTFail("a wrapper without its person must not decode")
        } catch let error as BasecampError {
            XCTAssertNotNil(error.decodeFailure)
        }
        XCTAssertEqual(hooks.failed, ["GetPersonProgress"])
    }

    // MARK: - X-Total-Count (step 6)

    private func totalCount(_ header: String?) -> Int? {
        let response = HTTPURLResponse(
            url: URL(string: "\(origin)/1/projects.json")!, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: header.map { ["X-Total-Count": $0] } ?? [:])!
        return parseTotalCountIfPresent(response)
    }

    func testTotalCountReadsANonNegativeDecimalInteger() {
        XCTAssertEqual(totalCount("75"), 75)
        XCTAssertEqual(totalCount("0"), 0, "zero is a count, not absence")
        XCTAssertEqual(totalCount(" 42\t"), 42, "surrounding whitespace is allowed")
    }

    func testTotalCountIsNilWhenAbsent() {
        XCTAssertNil(totalCount(nil))
    }

    func testTotalCountIsNilWhenNegative() {
        XCTAssertNil(totalCount("-3"))
    }

    func testTotalCountIsNilWhenNotDigitsOnly() {
        for value in ["abc", "1_000", "+3", "1,000", "1.5", "", " ", "3 4", "99999999999999999999999"] {
            XCTAssertNil(totalCount(value), "\(value.debugDescription) must not parse")
        }
    }

    // MARK: - Page

    func testPageIsACollectionAndEquatable() {
        let page = Page([1, 2, 3], next: "https://3.basecampapi.com/1/x.json?page=2", totalCount: nil)
        XCTAssertEqual(page.map { $0 * 2 }, [2, 4, 6])
        XCTAssertEqual(page[1], 2)
        XCTAssertTrue(page.hasNext)
        XCTAssertEqual(page, Page([1, 2, 3], next: page.next, totalCount: nil))
        XCTAssertFalse(Page<Int>([], next: nil, totalCount: 0).hasNext)
        // An empty page with a continuation is still a page with a next one.
        XCTAssertTrue(Page<Int>([], next: "https://3.basecampapi.com/1/x.json?page=2", totalCount: nil).hasNext)
    }
}

private final class OperationRecorder: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var _started: [String] = []
    private var _ended: [String] = []
    private var _failed: [String] = []

    var started: [String] { lock.withLock { _started } }
    var ended: [String] { lock.withLock { _ended } }
    var failed: [String] { lock.withLock { _failed } }

    func onOperationStart(_ info: OperationInfo) {
        lock.withLock { _started.append(info.operation) }
    }

    func onOperationEnd(_ info: OperationInfo, result: OperationResult) {
        lock.withLock {
            _ended.append(info.operation)
            if result.error != nil { _failed.append(info.operation) }
        }
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0

    func increment() -> Int {
        lock.withLock {
            value += 1
            return value
        }
    }
}

/// A server for the ETag-cache page reads: pages of projects, each with a
/// fixed ETag, answering a matching If-None-Match with a 304. By default the
/// 304 omits Link and X-Total-Count, as HTTP allows; `link304` gives it a Link
/// of its own.
private final class RevalidatingPages: @unchecked Sendable {
    private let lock = NSLock()
    private var _link304: String?
    private var _requests: [String] = []

    var link304: String? {
        get { lock.withLock { _link304 } }
        set { lock.withLock { _link304 = newValue } }
    }

    /// Requests so far, as "page<N>:<If-None-Match>".
    var requests: [String] { lock.withLock { _requests } }

    func handle(_ request: URLRequest) throws -> (Data, URLResponse) {
        let query = request.url?.query ?? ""
        let page = query.contains("page=2") ? 2 : 1
        let ifNoneMatch = request.value(forHTTPHeaderField: "If-None-Match")
        let link304 = lock.withLock { () -> String? in
            _requests.append("page\(page):\(ifNoneMatch ?? "")")
            return _link304
        }
        let etag = "\"page\(page)\""
        if ifNoneMatch == etag {
            var headers = ["ETag": etag]
            if let link304 { headers["Link"] = link304 }
            let response = HTTPURLResponse(
                url: request.url!, statusCode: 304, httpVersion: "HTTP/1.1", headerFields: headers)!
            return (Data(), response)
        }
        var headers = ["ETag": etag, "X-Total-Count": "75"]
        if page == 1 {
            headers["Link"] = "<\(origin)/999999999/projects.json?page=2>; rel=\"next\""
        }
        return try respond(
            request, page == 1 ? [projectJSON(1), projectJSON(2)] : [projectJSON(3)], headers: headers)
    }
}

/// A 304 need not repeat Link or X-Total-Count. With the ETag cache on, an
/// unchanged page answered by one that omits them must still read as the page
/// it stands for, not as the last page.
final class PageReadETagCacheTests: XCTestCase {
    private func account(_ server: RevalidatingPages) -> AccountClient {
        let transport = MockTransport { request in try server.handle(request) }
        return makeTestClient(transport: transport, enableCache: true).forAccount("999999999")
    }

    private let page2 = "\(origin)/999999999/projects.json?page=2"

    func testABare304KeepsTheNextLinkAndTotalCount() async throws {
        let server = RevalidatingPages()
        let account = account(server)

        _ = try await account.projects.listPage()
        let page = try await account.projects.listPage()

        XCTAssertEqual(server.requests, ["page1:", "page1:\"page1\""])
        XCTAssertEqual(page.items.map { $0.id }, [1, 2])
        XCTAssertEqual(page.next, page2)
        XCTAssertTrue(page.hasNext)
        XCTAssertEqual(page.totalCount, 75)
    }

    func testABare304KeepsAContinuationsTotalCount() async throws {
        let server = RevalidatingPages()
        let account = account(server)

        _ = try await account.projects.listPage(continuation: page2)
        let page = try await account.projects.listPage(continuation: page2)

        XCTAssertEqual(server.requests, ["page2:", "page2:\"page2\""])
        XCTAssertEqual(page.items.map { $0.id }, [3])
        XCTAssertNil(page.next)
        XCTAssertEqual(page.totalCount, 75)
    }

    func testA304sOwnLinkWinsAndIsRestoredByALaterBare304() async throws {
        let server = RevalidatingPages()
        let account = account(server)
        let moved = "\(origin)/999999999/projects.json?page=2&since=later"

        _ = try await account.projects.listPage()
        server.link304 = "<\(moved)>; rel=\"next\""
        let revalidated = try await account.projects.listPage()
        server.link304 = nil
        let again = try await account.projects.listPage()

        XCTAssertEqual(revalidated.next, moved)
        XCTAssertEqual(again.next, moved, "the 304's Link is stored back, so a later bare 304 restores it")
        XCTAssertEqual(again.totalCount, 75)
    }

    func testAWalkGoesOnPastAFirstPageAnsweredByABare304() async throws {
        let server = RevalidatingPages()
        let account = account(server)

        _ = try await account.projects.list()
        let again = try await account.projects.list()

        // Every page is conditional: the walk's later pages go through the
        // executor seam as page reads, which the ETag store covers too.
        XCTAssertEqual(server.requests, ["page1:", "page2:", "page1:\"page1\"", "page2:\"page2\""])
        XCTAssertEqual(again.items.map { $0.id }, [1, 2, 3])
        XCTAssertEqual(again.meta.totalCount, 75)
    }
}
