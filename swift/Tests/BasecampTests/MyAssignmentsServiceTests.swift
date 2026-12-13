import Foundation
import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// The by-project, assigned-to-others and paged completed lists: the cursor a
/// `Link` carries goes back as it came, a project that repeats stays repeated,
/// and the paged completed list asks for page 1. Bodies are the shared fixtures
/// in `spec/fixtures/my_assignments/`.
final class MyAssignmentsServiceTests: XCTestCase {
    /// A cursor with the escaped characters a decode and a rebuild would change.
    private static let cursor = "eyJwYWdlIjoyfQ%2B%2F%3D%3D"

    private func fixture(_ name: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // BasecampTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // swift
            .deletingLastPathComponent()  // <repo root>
        return try Data(
            contentsOf: repoRoot.appendingPathComponent("spec/fixtures/my_assignments/\(name).json"))
    }

    /// Answers a path's first request with `first` and a next link, and that
    /// link with `second`.
    private func twoPages(_ page: String, _ first: Data, _ second: Data) -> MockTransport {
        MockTransport { request in
            let url = request.url!
            let last = url.query == "page=\(page)"
            let response = HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                headerFields: last ? [:] : ["Link": "<\(url.path)?page=\(page)>; rel=\"next\""])!
            return (last ? second : first, response)
        }
    }

    private func sent(_ transport: MockTransport) -> [String] {
        transport.requests.map { recorded in
            let url = recorded.request.url!
            return url.path + (url.query.map { "?\($0)" } ?? "")
        }
    }

    func testByProjectListsFollowTheCursorAndKeepAProjectThatRepeats() async throws {
        for path in ["/999999999/my/assignments/buckets.json", "/999999999/my/assignings/buckets.json"] {
            let transport = twoPages(
                Self.cursor, try fixture("by_project"), try fixture("by_project_next_page"))
            let account = makeTestAccountClient(transport: transport)

            let projects = path.contains("assignings")
                ? try await account.myAssignments.listMyAssigningsByProject()
                : try await account.myAssignments.listMyAssignmentsByProject()

            XCTAssertEqual(sent(transport), [path, "\(path)?page=\(Self.cursor)"])
            XCTAssertEqual(projects.map { $0.id }, [2085958504, 2085958503, 2085958503])
            XCTAssertTrue(projects[0].starred)
            XCTAssertEqual(projects[0].lists[0].type, .todolist)
            XCTAssertEqual(projects[0].lists[0].title, "Marketing Campaign: TV Ad")
            XCTAssertEqual(projects[2].lists[0].assignments[0].content, "Lisa Larue")
        }
    }

    func testByProjectPageReadsOnePageAndFollowsItsContinuation() async throws {
        let transport = twoPages(
            Self.cursor, try fixture("by_project"), try fixture("by_project_next_page"))
        let account = makeTestAccountClient(transport: transport)

        let first = try await account.myAssignments.listMyAssignmentsByProjectPage()
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(first.items.count, 2)
        XCTAssertNil(first.totalCount)

        let last = try await account.myAssignments.listMyAssignmentsByProjectPage(continuation: first.next)
        XCTAssertEqual(last.items.map { $0.id }, [2085958503])
        XCTAssertFalse(last.hasNext)
        XCTAssertEqual(
            sent(transport).last, "/999999999/my/assignments/buckets.json?page=\(Self.cursor)")
    }

    func testOverdueAssigningsFollowTheCursor() async throws {
        let transport = twoPages(
            Self.cursor, try fixture("overdue_assignings"), Data(#"[{"id":2}]"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let overdue = try await account.myAssignments.listMyOverdueAssignings()

        let path = "/999999999/my/assignings/overdue.json"
        XCTAssertEqual(overdue.map { $0.id }, [1069479801, 2])
        XCTAssertEqual(sent(transport), [path, "\(path)?page=\(Self.cursor)"])
    }

    func testCompletedAssigningsSendNoPageUnlessAsked() async throws {
        let transport = twoPages("2", Data(#"[{"id":1}]"#.utf8), Data(#"[{"id":2}]"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let all = try await account.myAssignments.listMyCompletedAssignings()
        let pinned = try await account.myAssignments.listMyCompletedAssignings(options: .init(page: 2))

        let path = "/999999999/my/assignings/completed.json"
        XCTAssertEqual(all.count, 2)
        XCTAssertEqual(pinned.map { $0.id }, [2])
        XCTAssertEqual(sent(transport), [path, "\(path)?page=2", "\(path)?page=2"])
    }

    /// Without a page Basecamp answers the whole list; `page=1` is what makes
    /// it page.
    func testCompletedAssignmentsAskForPageOne() async throws {
        let transport = twoPages("2", Data(#"[{"id":1}]"#.utf8), Data(#"[{"id":2}]"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.myAssignments.myCompletedAssignments()
        let all = try await account.myAssignments.listMyCompletedAssignments()
        let first = try await account.myAssignments.listMyCompletedAssignmentsPage()
        _ = try await account.myAssignments.listMyCompletedAssignmentsPage(continuation: first.next)

        let path = "/999999999/my/assignments/completed.json"
        XCTAssertEqual(all.count, 2)
        XCTAssertEqual(
            sent(transport),
            [path, "\(path)?page=1", "\(path)?page=2", "\(path)?page=1", "\(path)?page=2"])
    }

    func testByProjectMapsForbidden() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 403, data: Data()))
        do {
            _ = try await account.myAssignments.listMyAssignmentsByProject()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("expected .forbidden, got \(error)") }
        }
    }
}
