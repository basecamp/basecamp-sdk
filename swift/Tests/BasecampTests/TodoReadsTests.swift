import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// The expanded to-do list read, the to-do set read and the loose to-do list.
/// Bodies are the shared fixtures in `spec/fixtures/`, read relative to this file.
final class TodoReadsTests: XCTestCase {

    private func fixture(_ path: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try Data(contentsOf: repoRoot.appendingPathComponent("spec/fixtures/\(path)"))
    }

    private func query(_ transport: MockTransport) throws -> [String: String] {
        let url = try XCTUnwrap(transport.lastRequest?.request.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
    }

    private func notFound() -> MockTransport {
        MockTransport(statusCode: 404, data: Data(#"{"error": "Not found"}"#.utf8))
    }

    func testExpandedReadSendsTheParamAndDecodesTheNestedMembers() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("todolists/get-expanded.json"))
        let account = makeTestAccountClient(transport: transport)

        let list = try await account.todolists.get(id: 1069479519, options: GetTodolistOptions(expanded: true))

        XCTAssertEqual(try query(transport)["expanded"], "true")
        XCTAssertEqual(list.plainTextDescription, "Parts and wiring for the locator.")
        XCTAssertEqual(list.remainingTodos?.map(\.id), [1069479520])
        XCTAssertEqual(list.recentlyCompletedTodos?.map(\.id), [1069479525])
        let group = try XCTUnwrap(list.groups?.first)
        XCTAssertEqual(group.id, 1069479600)
        XCTAssertEqual(group.remainingTodos?.map(\.id), [1069479601])
        XCTAssertNil(group.groups)
    }

    func testDefaultReadSendsNoExpandedParam() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("todolists/get.json"))
        let account = makeTestAccountClient(transport: transport)

        let list = try await account.todolists.get(id: 1069479519)

        XCTAssertNil(try query(transport)["expanded"])
        XCTAssertNil(list.remainingTodos)
        XCTAssertNil(list.groups)
    }

    func testExpandedReadSurfacesNotFound() async throws {
        let account = makeTestAccountClient(transport: notFound())
        do {
            _ = try await account.todolists.get(id: 999, options: GetTodolistOptions(expanded: true))
            XCTFail("expected notFound")
        } catch BasecampError.notFound {
        }
    }

    func testTodosetReadDecodesPreviewsHillChartAndAppTodoslistsUrl() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("todosets/get.json"))
        let account = makeTestAccountClient(transport: transport)

        let todoset = try await account.todosets.get(todosetId: 1069479338)

        XCTAssertEqual(todoset.todolists?.map(\.id), [1069479519, 1069479530])
        XCTAssertEqual(todoset.todolists?.first?.completedRatio, "0/3")
        XCTAssertEqual(todoset.todolists?.first?.description, "<div>Parts and wiring for the locator.</div>")
        XCTAssertNil(todoset.todolists?.last?.description)
        XCTAssertEqual(
            todoset.hillChartUrl,
            "https://3.basecampapi.com/195539477/buckets/2085958500/todosets/1069479338/hill.json")
        XCTAssertEqual(
            todoset.appTodoslistsUrl,
            "https://3.basecamp.com/195539477/buckets/2085958500/todosets/1069479338/todolists")
    }

    func testListTodosetTodosPassesStatusAndCompleted() async throws {
        let body = "[" + String(decoding: try fixture("todos/get.json"), as: UTF8.self) + "]"
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8))
        let account = makeTestAccountClient(transport: transport)

        let todos = try await account.todos.listTodosetTodos(
            bucketId: 2085958500, todosetId: 1069479338,
            options: ListTodosetTodosTodoOptions(status: "archived", completed: true))

        XCTAssertEqual(todos.map(\.id), [1069479520])
        XCTAssertEqual(
            transport.lastRequest?.request.url?.path,
            "/999999999/buckets/2085958500/todosets/1069479338/todos.json")
        let q = try query(transport)
        XCTAssertEqual(q["status"], "archived")
        XCTAssertEqual(q["completed"], "true")
    }

    func testListTodosetTodosSurfacesNotFound() async throws {
        let account = makeTestAccountClient(transport: notFound())
        do {
            _ = try await account.todos.listTodosetTodos(bucketId: 2, todosetId: 9)
            XCTFail("expected notFound")
        } catch BasecampError.notFound {
        }
    }
}
