import XCTest

@testable import Basecamp

/// Tests for the generated `InternalService`: operations only first-party
/// clients (Basecamp's own apps and CLI) may call. Personal access tokens and
/// third-party OAuth clients are refused with 404, which
/// `navigationAssignments`' error path pins; `navigationPings` pins the 403 a
/// caller who cannot ping gets.
final class InternalServiceTests: XCTestCase {
    private func url(_ transport: MockTransport) -> URLComponents? {
        transport.lastRequest?.request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
    }

    private func pingJSON(id: Int, title: String, named: Bool, campfireId: Int, extra: String) -> String {
        """
        {
            "id": \(id),
            "created_at": "2026-11-30T09:00:00.000Z",
            "updated_at": "2026-12-01T14:05:00.000Z",
            "title": "\(title)",
            "named": \(named),
            "avatar_url": "https://3.basecamp-static.com/195539477/circles/\(id)/avatar",
            "url": "https://3.basecampapi.com/195539477/circles/\(id)",
            "app_url": "https://3.basecamp.com/195539477/circles/\(id)",
            "bookmark_url": "https://3.basecampapi.com/195539477/my/bookmarks/BAh7.json",
            "room_url": "https://3.basecampapi.com/195539477/buckets/\(id)/chats/\(campfireId).json",
            "links": {
                "lines": "https://3.basecampapi.com/195539477/buckets/\(id)/chats/\(campfireId)/lines.json",
                "files": "https://3.basecampapi.com/195539477/buckets/\(id)/chats/\(campfireId)/uploads.json"
            },
            "people": [{"id": 1049715914, "name": "Victor Cooper"}],
            \(extra)
        }
        """
    }

    // MARK: - NavigationPings

    func testNavigationPingsDecodesUnreadsAndRecents() async throws {
        let unread = pingJSON(
            id: 2085958600, title: "Launch crew", named: true, campfireId: 1069479600,
            extra: """
                "unread_count": 3,
                "unread_at": "2026-12-01T14:05:00.000Z",
                "read_at": "2026-12-01T10:00:00.000Z",
                "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--a1b2.json",
                "text_excerpt": "Ship it Friday?",
                "text_excerpt_author": {"id": 1049715914, "name": "Victor Cooper"}
                """)
        let recent = pingJSON(
            id: 2085958601, title: "Cheryl Walters", named: false, campfireId: 1069479601,
            extra: """
                "text_excerpt": "Thanks!",
                "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--c3d4.json"
                """)
        let transport = MockTransport(
            statusCode: 200, data: Data(#"{"unreads": [\#(unread)], "recents": [\#(recent)]}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let nav = try await account.internal.navigationPings(options: NavigationPingsInternalOptions(limit: 5))

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(url(transport)?.path, "/999999999/my/navigation/pings.json")
        XCTAssertEqual(url(transport)?.queryItems, [URLQueryItem(name: "limit", value: "5")])
        XCTAssertEqual(nav.unreads.count, 1)
        XCTAssertEqual(nav.unreads[0].id, 2085958600)
        XCTAssertEqual(nav.unreads[0].unreadCount, 3)
        XCTAssertEqual(nav.unreads[0].textExcerpt, "Ship it Friday?")
        XCTAssertEqual(nav.unreads[0].textExcerptAuthor?.name, "Victor Cooper")
        XCTAssertEqual(nav.recents?.map(\.id), [2085958601])
    }

    func testNavigationPingsWithoutRecentsLeavesThemAbsent() async throws {
        let transport = MockTransport(statusCode: 200, data: Data(#"{"unreads": []}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let nav = try await account.internal.navigationPings()

        XCTAssertTrue(nav.unreads.isEmpty)
        XCTAssertNil(nav.recents, "recents is absent, not empty, when there are none")
        XCTAssertNil(url(transport)?.queryItems, "no limit is sent unless one is set")
    }

    func testNavigationPingsForbiddenWhenPingsAreDisabled() async throws {
        let transport = MockTransport(
            statusCode: 403, data: Data(#"{"error":"Pings have been disabled"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.internal.navigationPings()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
            XCTAssertEqual(error.httpStatusCode, 403)
        }
    }

    // MARK: - NavigationAssignments

    func testNavigationAssignmentsDecodesBothLists() async throws {
        let transport = MockTransport(
            statusCode: 200, data: Data(#"{"priorities": [], "non_priorities": []}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let nav = try await account.internal.navigationAssignments()

        XCTAssertTrue(nav.priorities.isEmpty)
        XCTAssertTrue(nav.nonPriorities.isEmpty)
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(url(transport)?.path, "/999999999/my/navigation/assignment.json")
    }

    func testNavigationAssignmentsNotFoundForARefusedClient() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.internal.navigationAssignments()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
            XCTAssertEqual(error.httpStatusCode, 404)
        }
    }
}
