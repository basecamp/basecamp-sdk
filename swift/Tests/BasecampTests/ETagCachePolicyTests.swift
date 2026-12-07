import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// The SDK's ETag cache as a store for the cache policy (SPEC §13 "Cache
/// Policy and Reactive Reads", §17), and the limits of its 304 mapping.
final class ETagCachePolicyTests: XCTestCase {
    private static let todoURL = "https://3.basecampapi.com/999999999/todos/42.json"

    private static func todoData(_ content: String = "Buy milk") throws -> Data {
        var json = fullTodoJSON(id: 42)
        json["content"] = content
        return try JSONSerialization.data(withJSONObject: json)
    }

    /// Answers 200 with an ETag until told otherwise.
    private func transport(_ status: @escaping @Sendable (URLRequest) -> Int) -> MockTransport {
        MockTransport { request in
            let code = status(request)
            let body = code == 200 ? try Self.todoData() : Data()
            return (body, makeHTTPResponse(url: request.url!.absoluteString, statusCode: code, headers: ["ETag": #""v1""#]))
        }
    }

    // MARK: - cacheOnly answers from the store, never the network

    func testACacheOnlyGetIsAnsweredFromTheETagCacheWithNoSend() async throws {
        let transport = transport { _ in 200 }
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount("999999999").todos
        _ = try await todos.get(todoId: 42)
        XCTAssertEqual(transport.requests.count, 1)

        let cached = try await todos.get(todoId: 42, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))

        XCTAssertEqual(cached.id, 42)
        XCTAssertEqual(transport.requests.count, 1, "a cache-only read sends nothing")
    }

    func testACacheOnlyGetWithNothingStoredIsACacheMissWithNoSend() async throws {
        let transport = transport { _ in 200 }
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount("999999999").todos

        do {
            _ = try await todos.get(todoId: 42, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("nothing stored")
        } catch let error as BasecampError {
            guard case .cacheMiss = error else { return XCTFail("expected cacheMiss, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 0)
    }

    func testObserveRunsItsCachePassOverTheETagCache() async throws {
        let transport = transport { _ in 200 }
        let account = makeTestClient(transport: transport, enableCache: true).forAccount("999999999")
        let read: @Sendable (RequestOptions) async throws -> Todo = { options in
            try await account.todos.get(todoId: 42, requestOptions: options)
        }

        var first: [Observed<Todo>.Source] = []
        for try await emission in account.observe(read) { first.append(emission.source) }
        var second: [Observed<Todo>.Source] = []
        for try await emission in account.observe(read) { second.append(emission.source) }

        XCTAssertEqual(first, [.network])
        XCTAssertEqual(second, [.cache, .network])
        XCTAssertEqual(transport.requests.count, 2, "each observe made one network request; the cache passes sent nothing")
    }

    // MARK: - A merge read validates the caller's options before rewriting them

    func testAMergeReadRefusesAnInvalidCallerCacheControlBeforeSending() async throws {
        let transport = transport { _ in 200 }
        let todos = makeTestClient(transport: transport).forAccount("999999999").todos

        do {
            _ = try await todos.update(
                todoId: 42, req: UpdateTodoRequest(content: "New"),
                requestOptions: RequestOptions(headers: ["Cache-Control": "no-store\r\nX-Injected: 1"]))
            XCTFail("expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("expected usage, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 0, "refused before the read")
    }

    // MARK: - Only the SDK's own conditional GET maps a 304 to the cached body

    func testAPutAnswered304IsAnErrorNotACachedSuccess() async throws {
        let transport = transport { $0.httpMethod == "GET" ? 200 : 304 }
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount("999999999").todos
        _ = try await todos.get(todoId: 42)

        do {
            _ = try await todos.replace(todoId: 42, req: ReplaceTodoRequest(content: "New"))
            XCTFail("a 304 to a write is not a successful write")
        } catch let error as BasecampError {
            guard case .api(_, let status, _, _, _, _) = error else { return XCTFail("expected api, got \(error)") }
            XCTAssertEqual(status, 304)
        }
    }

    func testACallersIfModifiedSinceIsItsOwnConditionalGet() async throws {
        let transport = transport { $0.value(forHTTPHeaderField: "If-Modified-Since") == nil ? 200 : 304 }
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount("999999999").todos
        _ = try await todos.get(todoId: 42)

        do {
            _ = try await todos.get(
                todoId: 42,
                requestOptions: RequestOptions(headers: ["If-Modified-Since": "Wed, 21 Oct 2015 07:28:00 GMT"]))
            XCTFail("the caller's own 304 is not mapped to the SDK's cached body")
        } catch let error as BasecampError {
            guard case .api(_, let status, _, _, _, _) = error else { return XCTFail("expected api, got \(error)") }
            XCTAssertEqual(status, 304)
        }
        let conditional = try XCTUnwrap(transport.requests.last?.request)
        XCTAssertNil(conditional.value(forHTTPHeaderField: "If-None-Match"), "the SDK steps aside")
    }
}
