import XCTest

@testable import Basecamp

/// Tests for `ProjectsService.listProjectsDirectory` and `home`, and for
/// `TodolistGroupsService.ungroupTodolistGroup`, whose route fixes a query
/// literal (`?ungroup=true`) that has to reach the wire as a real query item.
final class ProjectsDirectoryHomeUngroupTests: XCTestCase {
    private func url(_ transport: MockTransport) -> URLComponents? {
        transport.lastRequest?.request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
    }

    // MARK: - Directory

    func testListProjectsDirectorySendsItsFiltersAndDecodesEntries() async throws {
        let body = """
            [
                {"id": 2085958499, "status": "active", "name": "Launch",
                 "app_url": "https://3.basecamp.com/999999999/projects/2085958499", "people": {"team": {"count": 0, "sample": []}},
                 "bookmark_url": "https://3.basecampapi.com/999999999/my/bookmarks/BAh7.json",
                 "star_url": "https://3.basecampapi.com/999999999/buckets/2085958499/stars.json",
                 "bookmarked": true, "color": "#3b8fd8", "can_join": false, "client_name": "Honcho Design"},
                {"id": 2085958500, "status": "archived", "name": "Launch party",
                 "app_url": "https://3.basecamp.com/999999999/projects/2085958500", "people": {"team": {"count": 0, "sample": []}},
                 "bookmark_url": "https://3.basecampapi.com/999999999/my/bookmarks/BAh8.json",
                 "star_url": "https://3.basecampapi.com/999999999/buckets/2085958500/stars.json",
                 "bookmarked": false, "color": null, "can_join": true}
            ]
            """
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8))
        let account = makeTestAccountClient(transport: transport)

        let entries = try await account.projects.listProjectsDirectory(
            options: ListProjectsDirectoryProjectOptions(nameFilter: "Launch", showArchivedAndTrashed: true))

        XCTAssertEqual(url(transport)?.path, "/999999999/projects/directory.json")
        let query = url(transport)?.queryItems ?? []
        XCTAssertTrue(query.contains(URLQueryItem(name: "name_filter", value: "Launch")), "\(query)")
        XCTAssertTrue(query.contains(URLQueryItem(name: "show_archived_and_trashed", value: "true")), "\(query)")
        XCTAssertEqual(entries.map(\.id), [2085958499, 2085958500])
        XCTAssertEqual(entries[0].color, "#3b8fd8")
        XCTAssertEqual(entries[0].clientName, "Honcho Design")
        XCTAssertNil(entries[1].color, "an unset colour is JSON null")
        XCTAssertTrue(entries[1].canJoin)
    }

    func testListProjectsDirectorySendsInactiveView() async throws {
        let transport = MockTransport(statusCode: 200, data: Data("[]".utf8))
        let account = makeTestAccountClient(transport: transport)

        let entries = try await account.projects.listProjectsDirectory(
            options: ListProjectsDirectoryProjectOptions(view: "inactive"))

        XCTAssertEqual(url(transport)?.queryItems, [URLQueryItem(name: "view", value: "inactive")])
        XCTAssertTrue(entries.isEmpty)
    }

    func testListProjectsDirectoryForbidden() async throws {
        let transport = MockTransport(statusCode: 403, data: Data(#"{"error":"Forbidden"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.projects.listProjectsDirectory()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
        }
    }

    // MARK: - Home

    func testHomeDecodesStacksWithBookmarkedAndTheRootOrder() async throws {
        let body = """
            {
                "projects": [],
                "stacks": [
                    {"id": 2085958700, "name": "Marketing", "type": "Stack", "is_emoji_only_name": false,
                     "created_at": "2026-02-01T09:00:00.000Z", "updated_at": "2026-11-01T09:00:00.000Z",
                     "bucket_ids": [2085958499], "color": null, "image_url": null,
                     "gauges_url": "https://3.basecampapi.com/999999999/reports/gauges.json?bucket_ids=2085958499",
                     "gauges_app_url": "https://3.basecamp.com/999999999/reports/gauges?bucket_ids=2085958499",
                     "star_url": "https://3.basecampapi.com/999999999/buckets/2085958700/stars.json",
                     "url": "https://3.basecampapi.com/999999999/stacks/2085958700.json",
                     "bookmarked": true},
                    {"id": 2085958701, "name": "Archive", "type": "Stack", "is_emoji_only_name": false,
                     "created_at": "2026-02-01T09:00:00.000Z", "updated_at": "2026-11-01T09:00:00.000Z",
                     "bucket_ids": [], "color": null, "image_url": null, "gauges_url": null,
                     "star_url": "https://3.basecampapi.com/999999999/buckets/2085958701/stars.json",
                     "url": "https://3.basecampapi.com/999999999/stacks/2085958701.json",
                     "bookmarked": false}
                ],
                "ordered_root_bucket_ids": [2085958700, 2085958499]
            }
            """
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8))
        let account = makeTestAccountClient(transport: transport)

        let home = try await account.projects.home()

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(url(transport)?.path, "/999999999/home.json")
        XCTAssertTrue(home.projects.isEmpty)
        XCTAssertEqual(home.stacks.map(\.id), [2085958700, 2085958701])
        XCTAssertEqual(home.stacks[0].bookmarked, true)
        // gauges_url is the API's gauges list, gauges_app_url the web page; a
        // server that sends no gauges_app_url (the second stack) still decodes.
        XCTAssertEqual(home.stacks[0].gaugesUrl, "https://3.basecampapi.com/999999999/reports/gauges.json?bucket_ids=2085958499")
        XCTAssertEqual(home.stacks[0].gaugesAppUrl, "https://3.basecamp.com/999999999/reports/gauges?bucket_ids=2085958499")
        XCTAssertNil(home.stacks[1].gaugesUrl)
        XCTAssertNil(home.stacks[1].gaugesAppUrl)
        XCTAssertEqual(home.orderedRootBucketIds, [2085958700, 2085958499])
    }

    func testHomeNotFound() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.projects.home()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
        }
    }

    // MARK: - Ungroup

    /// Ungroup shares its route with the plain DELETE that archives a group with
    /// its to-dos still in it; only `ungroup=true` tells BC3 to dissolve it.
    func testUngroupSendsUngroupTrueAsAQueryItem() async throws {
        let transport = MockTransport(statusCode: 204)
        let account = makeTestAccountClient(transport: transport)

        try await account.todolistGroups.ungroupTodolistGroup(todolistId: 1069479400, groupId: 1069479600)

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "DELETE")
        let components = try XCTUnwrap(url(transport))
        XCTAssertEqual(components.path, "/999999999/todolists/1069479400/groups/1069479600.json")
        XCTAssertFalse(components.percentEncodedPath.contains("%3F"), components.percentEncodedPath)
        XCTAssertEqual(components.queryItems, [URLQueryItem(name: "ungroup", value: "true")])
    }

    /// `parent_id` joins the literal in one query: a second `?` would leave it
    /// inside the `ungroup` value, where BC3 never reads it.
    func testUngroupSendsParentIdBesideTheLiteral() async throws {
        let transport = MockTransport(statusCode: 204)
        let account = makeTestAccountClient(transport: transport)

        try await account.todolistGroups.ungroupTodolistGroup(
            todolistId: 1069479400, groupId: 1069479600,
            options: UngroupTodolistGroupTodolistGroupOptions(parentId: 1069479700))

        let components = try XCTUnwrap(url(transport))
        XCTAssertEqual(components.path, "/999999999/todolists/1069479400/groups/1069479600.json")
        XCTAssertEqual(components.queryItems, [
            URLQueryItem(name: "ungroup", value: "true"),
            URLQueryItem(name: "parent_id", value: "1069479700"),
        ])
    }

    func testUngroupNotFound() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            try await account.todolistGroups.ungroupTodolistGroup(todolistId: 1, groupId: 2)
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
        }
    }
}
