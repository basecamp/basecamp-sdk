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

    /// Cards and steps as bc3's shared assignable view sends them: the card
    /// table lists keep their types, an on hold section keeps its own id with
    /// its column's URL, a step rides in its card's or to-do's children, and a
    /// card listed only for its step can have no assignees.
    func testByProjectListsDecodeCardsAndSteps() async throws {
        let mine = try await makeTestAccountClient(transport: twoPages(
            Self.cursor, try fixture("by_project_cards"), Data("[]".utf8)
        )).myAssignments.listMyAssignmentsByProjectPage()
        let lists = mine.items[0].lists
        XCTAssertEqual(
            lists.map { $0.type }, [.kanbanTriage, .kanbanColumn, .kanbanOnHold, .todoset, .todolist])
        XCTAssertTrue(lists.allSatisfy { $0.type.isKnown })

        let column = lists[1], onHold = lists[2]
        XCTAssertNotEqual(onHold.id, column.id)
        XCTAssertEqual(onHold.appUrl, column.appUrl)
        XCTAssertEqual(onHold.assignments[0].parent.id, onHold.id)

        let card = column.assignments[0]
        XCTAssertEqual(card.type, "card")
        let step = try XCTUnwrap(card.children.first)
        XCTAssertEqual(step.type, "step")
        XCTAssertEqual(step.parent.id, card.id)
        XCTAssertEqual(step.dueOn?.description, "2026-12-16")
        XCTAssertEqual(step.appUrl, card.appUrl + "#__recording_1069480922")

        let todo = lists[4].assignments[0]
        XCTAssertEqual(todo.children.map { $0.type }, ["step"])
        XCTAssertNotEqual(todo.assignees.first?.id, todo.children.first?.assignees.first?.id)

        let assigned = try await makeTestAccountClient(transport: twoPages(
            Self.cursor, try fixture("assignings_by_project_cards"), Data("[]".utf8)
        )).myAssignments.listMyAssigningsByProjectPage()
        XCTAssertEqual(assigned.items[0].lists.map { $0.type }, [.kanbanNotNowColumn, .kanbanColumn])
        let unassigned = assigned.items[0].lists[1].assignments[0]
        XCTAssertEqual(unassigned.assignees.count, 0)
        XCTAssertEqual(unassigned.children.map { $0.type }, ["step"])

        let overdue = try await makeTestAccountClient(transport: twoPages(
            Self.cursor, try fixture("overdue_assignings_steps"), Data("[]".utf8)
        )).myAssignments.listMyOverdueAssigningsPage()
        XCTAssertEqual(overdue.items.map { $0.type }, ["step", "card"])
        XCTAssertEqual(overdue.items[0].parent.id, 1069480921)
        XCTAssertEqual(overdue.items[0].children.count, 0)
    }

    /// One assignment, as the array a page answers.
    private func assignment(_ id: Int) -> Data {
        Data(#"""
        [{"id":\#(id),"content":"Task","app_url":"https://3.basecamp.com/999999999/buckets/2/todos/\#(id)",
          "starts_on":null,"due_on":null,"completed":false,"type":"todo","assignees":[],"comments_count":0,
          "has_description":false,"children":[],
          "bucket":{"id":2,"name":"Project","app_url":"https://3.basecamp.com/999999999/projects/2"},
          "parent":{"id":20,"title":"List","app_url":"https://3.basecamp.com/999999999/buckets/2/todolists/20"}}]
        """#.utf8)
    }

    func testOverdueAssigningsFollowTheCursor() async throws {
        let transport = twoPages(
            Self.cursor, try fixture("overdue_assignings"), assignment(2))
        let account = makeTestAccountClient(transport: transport)

        let overdue = try await account.myAssignments.listMyOverdueAssignings()

        let path = "/999999999/my/assignings/overdue.json"
        XCTAssertEqual(overdue.map { $0.id }, [1069479801, 2])
        XCTAssertEqual(sent(transport), [path, "\(path)?page=\(Self.cursor)"])
    }

    func testCompletedAssigningsSendNoPageUnlessAsked() async throws {
        let transport = twoPages("2", assignment(1), assignment(2))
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
        let transport = twoPages("2", assignment(1), assignment(2))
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
