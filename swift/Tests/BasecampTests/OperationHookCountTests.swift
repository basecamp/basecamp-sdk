import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// onOperationStart and onOperationEnd fire exactly once per call, and
/// onRequestStart and onRequestEnd once per request (SPEC §12),
/// whatever the outcome, on the default stack and under an app executor.
final class OperationHookCountTests: XCTestCase {
    private enum Outcome: CaseIterable { case success, httpError, transportError, cancellation }

    private static func todoBody() -> Data { try! JSONSerialization.data(withJSONObject: fullTodoJSON(id: 42)) }

    func testDefaultStack() async throws {
        for outcome in Outcome.allCases {
            let hooks = OperationCounter()
            let entered = Flag()
            let transport = MockTransport { request in
                let url = request.url!.absoluteString
                switch outcome {
                case .success: return (Self.todoBody(), makeHTTPResponse(url: url))
                case .httpError: return (Data("{}".utf8), makeHTTPResponse(url: url, statusCode: 404))
                case .transportError: throw URLError(.notConnectedToInternet)
                case .cancellation:
                    entered.set()
                    try await Task.sleep(nanoseconds: 30_000_000_000)
                    return (Self.todoBody(), makeHTTPResponse(url: url))
                }
            }
            let todos = makeTestClient(transport: transport, hooks: hooks).forAccount("999999999").todos
            try await Self.call(outcome, entered: entered) { _ = try await todos.get(todoId: 42) }
            XCTAssertEqual(hooks.counts.starts, 1, "default stack, \(outcome): onOperationStart")
            XCTAssertEqual(hooks.counts.ends, 1, "default stack, \(outcome): onOperationEnd")
            XCTAssertEqual(hooks.requestCounts.starts, 1, "default stack, \(outcome): onRequestStart")
            XCTAssertEqual(hooks.requestCounts.ends, 1, "default stack, \(outcome): onRequestEnd")
        }
    }

    func testAppExecutor() async throws {
        for outcome in Outcome.allCases {
            let hooks = OperationCounter()
            let entered = Flag()
            let executor = TestExecutor { _ in
                switch outcome {
                case .success: return ExecutorResponse(status: 200, body: Self.todoBody())
                case .httpError: return ExecutorResponse(status: 404, body: Data("{}".utf8))
                case .transportError: throw URLError(.notConnectedToInternet)
                case .cancellation:
                    entered.set()
                    try await Task.sleep(nanoseconds: 30_000_000_000)
                    return ExecutorResponse(status: 200, body: Self.todoBody())
                }
            }
            let todos = try makeExecutorClient(executor, hooks: hooks).forAccount("999999999").todos
            try await Self.call(outcome, entered: entered) { _ = try await todos.get(todoId: 42) }
            XCTAssertEqual(hooks.counts.starts, 1, "app executor, \(outcome): onOperationStart")
            XCTAssertEqual(hooks.counts.ends, 1, "app executor, \(outcome): onOperationEnd")
            XCTAssertEqual(hooks.requestCounts.starts, 1, "app executor, \(outcome): onRequestStart")
            XCTAssertEqual(hooks.requestCounts.ends, 1, "app executor, \(outcome): onRequestEnd")
        }
    }

    /// SPEC §13 "A final status, 200 to 599": anything else from an app
    /// executor is a usage error naming it, with the hooks still paired.
    func testAnExecutorStatusOutside200To599IsAUsageErrorNamingIt() async throws {
        for status in [100, 103, 199, 600, 0, -1] {
            let hooks = OperationCounter()
            let executor = TestExecutor { _ in ExecutorResponse(status: status, body: Self.todoBody()) }
            let todos = try makeExecutorClient(executor, enableRetry: false, hooks: hooks).forAccount("999999999").todos
            do {
                _ = try await todos.get(todoId: 42)
                XCTFail("\(status) was accepted")
            } catch let error as BasecampError {
                if case .usage(let message, _) = error {
                    XCTAssertTrue(message.contains("\(status)"), "\(status): \(message)")
                } else {
                    XCTFail("\(status): expected usage, got \(error)")
                }
            }
            XCTAssertEqual(hooks.counts.starts, 1, "\(status): onOperationStart")
            XCTAssertEqual(hooks.counts.ends, 1, "\(status): onOperationEnd")
            XCTAssertEqual(hooks.requestCounts.starts, 1, "\(status): onRequestStart")
            XCTAssertEqual(hooks.requestCounts.ends, 1, "\(status): onRequestEnd")
        }
        let ok = try makeExecutorClient(TestExecutor { _ in ExecutorResponse(status: 200, body: Self.todoBody()) })
        let todo = try await ok.forAccount("999999999").todos.get(todoId: 42)
        XCTAssertEqual(todo.id, 42, "200 accepted")
        let edge = try makeExecutorClient(
            TestExecutor { _ in ExecutorResponse(status: 599, body: Data("{}".utf8)) }, enableRetry: false)
        do {
            _ = try await edge.forAccount("999999999").todos.get(todoId: 42)
            XCTFail("599 is an error status")
        } catch let error as BasecampError {
            if case .usage = error { XCTFail("599 is in range, mapped by §6, got \(error)") }
        }
    }

    /// Runs the call; for cancellation, cancels it once the request is in flight.
    private static func call(
        _ outcome: Outcome, entered: Flag, _ body: @escaping @Sendable () async throws -> Void
    ) async throws {
        let task = Task { try await body() }
        if outcome == .cancellation {
            while !entered.isSet { try await Task.sleep(nanoseconds: 5_000_000) }
            task.cancel()
        }
        let result = await task.result
        switch (outcome, result) {
        case (.success, .success): break
        case (.success, .failure(let error)): XCTFail("success threw \(error)")
        case (_, .success): XCTFail("\(outcome) succeeded")
        case (_, .failure): break
        }
    }
}

private final class OperationCounter: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var starts = 0
    private var ends = 0
    private var requestStarts = 0
    private var requestEnds = 0
    var counts: (starts: Int, ends: Int) { lock.withLock { (starts, ends) } }
    var requestCounts: (starts: Int, ends: Int) { lock.withLock { (requestStarts, requestEnds) } }
    func onOperationStart(_ info: OperationInfo) { lock.withLock { starts += 1 } }
    func onOperationEnd(_ info: OperationInfo, result: OperationResult) { lock.withLock { ends += 1 } }
    func onRequestStart(_ info: RequestInfo) { lock.withLock { requestStarts += 1 } }
    func onRequestEnd(_ info: RequestInfo, result: RequestResult) { lock.withLock { requestEnds += 1 } }
}
