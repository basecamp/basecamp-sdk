import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §13 "The executor's own errors are the app's": under an app executor,
/// an error the executor throws reaches the caller as the same instance, not
/// wrapped, copied or projected. Only the typed outcomes, cancellation, a
/// `BasecampError`, and a download's hop 1 keep a mapping.
final class ExecutorErrorPassThroughTests: XCTestCase {
    private let accountId = "999999999"
    private static let json = ["Content-Type": "application/json"]

    /// An app's own error type. A class, so identity is checkable.
    private final class AppError: Error, @unchecked Sendable {}

    private final class OperationLog: BasecampHooks, @unchecked Sendable {
        private let lock = NSLock()
        private var _errors: [(any Error)?] = []
        private var _requestEnds: [Int] = []
        var errors: [(any Error)?] { lock.withLock { _errors } }
        var requestEnds: [Int] { lock.withLock { _requestEnds } }
        func onOperationEnd(_ info: OperationInfo, result: OperationResult) { lock.withLock { _errors.append(result.error) } }
        func onRequestEnd(_ info: RequestInfo, result: RequestResult) { lock.withLock { _requestEnds.append(result.statusCode) } }
    }

    /// Runs `call`, which must fail, and returns its error.
    private func failure<T>(_ call: () async throws -> T, file: StaticString = #filePath, line: UInt = #line) async -> any Error {
        do {
            _ = try await call()
            XCTFail("expected the call to fail", file: file, line: line)
            return CancellationError()
        } catch {
            return error
        }
    }

    private func assertSame(_ error: any Error, _ thrown: AppError, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue((error as? AppError) === thrown, "expected the executor's own instance, got \(error)", file: file, line: line)
    }

    // MARK: - A service call

    func testAnExecutorsErrorReachesTheCallerAndTheOperationHookAsTheSameInstance() async throws {
        let thrown = AppError()
        let log = OperationLog()
        let executor = TestExecutor { _ in throw thrown }
        let account = try makeExecutorClient(executor, enableRetry: true, hooks: log).forAccount(accountId)

        let error = await failure { try await account.projects.list() }

        assertSame(error, thrown)
        XCTAssertEqual(executor.count, 1, "never resent")
        // RequestResult carries no error in Swift; the request still ends, statusless.
        XCTAssertEqual(log.requestEnds, [0])
        XCTAssertEqual(log.errors.count, 1)
        XCTAssertTrue((log.errors.first.flatMap { $0 } as? AppError) === thrown, "onOperationEnd sees the caller's instance")
    }

    func testTheTypedOutcomesAndCancellationStillMap() async throws {
        let miss = await failure { try await makeExecutorClient(TestExecutor { _ in throw ExecutorError.cacheMiss })
            .forAccount(self.accountId).projects.list() }
        guard case .cacheMiss(_, nil)? = miss as? BasecampError else { return XCTFail("got \(miss)") }

        let timeout = await failure { try await makeExecutorClient(TestExecutor { _ in throw ExecutorError.timedOut })
            .forAccount(self.accountId).projects.list() }
        guard case .network? = timeout as? BasecampError else { return XCTFail("got \(timeout)") }
        XCTAssertEqual((timeout as? BasecampError)?.isRetryable, true)

        let cancelled = await failure { try await makeExecutorClient(TestExecutor { _ in throw URLError(.cancelled) })
            .forAccount(self.accountId).projects.list() }
        XCTAssertTrue(cancelled is CancellationError, "got \(cancelled)")

        // URLSession's word for a cache miss, on a cache-only read.
        let refusal = await failure { try await makeExecutorClient(TestExecutor { _ in throw URLError(.cannotLoadFromNetwork) })
            .forAccount(self.accountId).projects.list(requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly)) }
        guard case .cacheMiss? = refusal as? BasecampError else { return XCTFail("got \(refusal)") }
    }

    func testAnExecutorsBasecampErrorSurfacesAsItIs() async throws {
        let usage = BasecampError.network(message: "app said offline", cause: nil)
        let error = await failure { try await makeExecutorClient(TestExecutor { _ in throw usage })
            .forAccount(self.accountId).projects.list() }
        guard case .network(let message, nil)? = error as? BasecampError else { return XCTFail("got \(error)") }
        XCTAssertEqual(message, "app said offline")
    }

    // MARK: - A download's hop 1 keeps its projection (SPEC §9, §14)

    func testADownloadsHop1ErrorIsStillTheOpaqueNetworkError() async throws {
        let thrown = AppError()
        let executor = TestExecutor { _ in throw thrown }
        let account = try makeExecutorClient(executor).forAccount(accountId)

        let error = await failure {
            try await account.downloadURL("https://3.basecampapi.com/\(self.accountId)/blobs/abc/download/report.txt?sig=secret")
        }

        guard case .network(let message, let cause)? = error as? BasecampError else { return XCTFail("got \(error)") }
        XCTAssertEqual(message, "Network error")
        XCTAssertNil(cause, "the executor's instance is never chained on hop 1")
    }

    // MARK: - A wrapped DefaultExecutor still speaks the SDK's errors

    private struct Wrapper: RequestExecutor {
        let inner: any RequestExecutor
        func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse { try await inner.execute(request) }
    }

    private static func pagedTransport(failingWith failure: any Error = URLError(.notConnectedToInternet)) -> MockTransport {
        MockTransport { request in
            guard request.url?.query?.contains("page=2") == true else {
                return (Data("[]".utf8), makeHTTPResponse(
                    url: request.url!.absoluteString,
                    headers: ["Link": "<https://3.basecampapi.com/999999999/projects.json?page=2>; rel=\"next\""]))
            }
            throw failure
        }
    }

    func testAFollowUpPagesTypedOutcomeSurvivesAWrappedDefaultExecutor() async throws {
        // A follow-up page's error reaches typedOutcome as the transport threw
        // it; one already in the executor vocabulary is the outcome, not a
        // send failure, as it was before the default executor mapped errors.
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false),
            transport: Self.pagedTransport(failingWith: ExecutorError.cacheMiss))
        let account = try makeExecutorClient(Wrapper(inner: inner)).forAccount(accountId)
        let error = await failure { try await account.projects.list() }
        guard case .cacheMiss? = error as? BasecampError else { return XCTFail("expected cacheMiss, got \(error)") }
    }

    func testAWrappedDefaultExecutorSurfacesAFollowUpPagesTransportFailureAsNetwork() async throws {
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: Self.pagedTransport())
        let account = try makeExecutorClient(Wrapper(inner: inner)).forAccount(accountId)

        let error = await failure { try await account.projects.list() }

        guard case .network(_, let cause)? = error as? BasecampError else { return XCTFail("expected network, got \(error)") }
        XCTAssertEqual((cause as? URLError)?.code, .notConnectedToInternet)
    }

    func testAWrappedDefaultExecutorSurfacesAFirstRequestTransportFailureAsNetwork() async throws {
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false),
            transport: MockTransport { _ in throw URLError(.notConnectedToInternet) })
        let account = try makeExecutorClient(Wrapper(inner: inner)).forAccount(accountId)

        let error = await failure { try await account.projects.list() }

        guard case .network? = error as? BasecampError else { return XCTFail("expected network, got \(error)") }
    }

    private struct FailingTokenProvider: TokenProvider {
        let error: AppError
        func accessToken() async throws -> String { throw error }
    }

    func testAWrappedDefaultExecutorsAuthFailureIsTheStrategysOwnError() async throws {
        // The token provider is the app's code: its error reaches the caller as
        // it was thrown, as it does from a client with no executor.
        let thrown = AppError()
        let inner = DefaultExecutor(
            tokenProvider: FailingTokenProvider(error: thrown), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: MockTransport(statusCode: 200))
        let account = try makeExecutorClient(Wrapper(inner: inner)).forAccount(accountId)
        let error = await failure { try await account.projects.list() }
        assertSame(error, thrown)
    }

    func testAWrappedDefaultExecutorsTimeoutShapedAuthErrorReadsAsTheTimeoutOutcome() async throws {
        // SPEC §13: the client reads an executor's throw by its shape and
        // cannot tell, from outside, whose code inside threw it. An auth
        // strategy's error shaped like a timeout reads as that outcome.
        struct Throwing: AuthStrategy {
            func authenticate(_ request: inout URLRequest) async throws {
                throw BasecampError.network(message: "token endpoint timed out", cause: URLError(.timedOut))
            }
        }
        let inner = DefaultExecutor(
            auth: Throwing(), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false),
            transport: MockTransport(statusCode: 200))
        let account = try makeExecutorClient(Wrapper(inner: inner)).forAccount(accountId)

        let error = await failure { try await account.projects.list() }

        guard case .network(let message, let cause)? = error as? BasecampError else {
            return XCTFail("expected network, got \(error)")
        }
        XCTAssertEqual(message, "Request timed out")
        XCTAssertTrue(cause is ExecutorError, "got \(String(describing: cause))")
    }

    func testAWrappedDefaultExecutorsAuthBasecampErrorAndCancellationKeepTheirMeaning() async throws {
        struct Throwing: AuthStrategy {
            let error: any Error
            func authenticate(_ request: inout URLRequest) async throws { throw error }
        }
        let verdict = BasecampError.auth(message: "no token", hint: nil, requestId: nil)
        let inner = DefaultExecutor(
            auth: Throwing(error: verdict), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: MockTransport(statusCode: 200))
        let account = try makeExecutorClient(Wrapper(inner: inner)).forAccount(accountId)
        let authError = await failure { try await account.projects.list() }
        guard case .auth? = authError as? BasecampError else { return XCTFail("expected auth, got \(authError)") }

        let cancelled = DefaultExecutor(
            auth: Throwing(error: CancellationError()), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: MockTransport(statusCode: 200))
        let cancelledAccount = try makeExecutorClient(Wrapper(inner: cancelled)).forAccount(accountId)
        let cancellation = await failure { try await cancelledAccount.projects.list() }
        XCTAssertTrue(cancellation is CancellationError, "got \(cancellation)")
    }

    func testTheExecutorlessClientsAuthFailureIsTheStrategysOwnError() async throws {
        let thrown = AppError()
        let client = BasecampClient(
            tokenProvider: FailingTokenProvider(error: thrown), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"))
        let error = await failure { try await client.forAccount(accountId).projects.list() }
        assertSame(error, thrown)
    }

    func testTheExecutorlessClientsFollowUpPageFailureIsUnchanged() async throws {
        // The default stack itself is untouched: a client with no executor
        // surfaces a follow-up page's projected transport error as it always has.
        let account = makeTestClient(transport: Self.pagedTransport()).forAccount(accountId)

        let error = await failure { try await account.projects.list() }

        XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet, "got \(error)")
    }

    // MARK: - Walks, page reads and reactive reads

    func testAFollowUpPagesExecutorErrorReachesTheCallerAsTheSameInstance() async throws {
        let thrown = AppError()
        let executor = TestExecutor { request in
            guard request.url.query?.contains("page=2") == true else {
                return ExecutorResponse(
                    status: 200,
                    headers: ["Content-Type": "application/json",
                              "Link": "<https://3.basecampapi.com/999999999/projects.json?page=2>; rel=\"next\""],
                    body: Data("[]".utf8))
            }
            throw thrown
        }
        let account = try makeExecutorClient(executor).forAccount(accountId)

        assertSame(await failure { try await account.projects.list() }, thrown)
        let first = try await account.projects.listPage()
        assertSame(await failure { try await account.projects.listPage(continuation: first.next) }, thrown)
    }

    func testObserveAndObservePagesEndWithTheExecutorsInstance() async throws {
        let thrown = AppError()
        let account = try makeExecutorClient(TestExecutor { _ in throw thrown }).forAccount(accountId)

        var observed: (any Error)?
        do {
            for try await _ in account.observe({ options in try await account.projects.get(projectId: 1, requestOptions: options) }) {}
        } catch { observed = error }
        XCTAssertTrue((observed as? AppError) === thrown, "observe: got \(String(describing: observed))")

        var observedPages: (any Error)?
        do {
            for try await _ in account.observePages({ continuation, options in
                try await account.projects.listPage(continuation: continuation, requestOptions: options)
            }) {}
        } catch { observedPages = error }
        XCTAssertTrue((observedPages as? AppError) === thrown, "observePages: got \(String(describing: observedPages))")
    }

    // MARK: - Composites (SPEC §18): branches that read a BasecampError pass others through

    func testMergeSafeCompositesPassTheExecutorsInstanceThroughTheirMergeRead() async throws {
        let thrown = AppError()
        let executor = TestExecutor { _ in throw thrown }
        let account = try makeExecutorClient(executor).forAccount(accountId)

        // Each merge read's catch restates only a decode failure.
        assertSame(await failure { try await account.todolists.update(id: 2, req: UpdateTodolistRequest(name: "x")) }, thrown)
        assertSame(await failure { try await account.documents.update(documentId: 2, req: UpdateDocumentRequest(title: "x")) }, thrown)
        assertSame(await failure {
            try await account.schedules.updateEntry(entryId: 2, req: UpdateScheduleEntryRequest(summary: "x"))
        }, thrown)
        // No catch of their own: covered so a later one cannot swallow it.
        assertSame(await failure { try await account.todos.update(todoId: 2, req: UpdateTodoRequest(content: "x")) }, thrown)
        XCTAssertEqual(executor.requests.map(\.method), ["GET", "GET", "GET", "GET"], "nothing written after a failed read")
    }

    func testSummarizesCampfireDiscoveryPassesTheExecutorsInstanceThroughItsNotFoundBranch() async throws {
        let thrown = AppError()
        let account = try makeExecutorClient(TestExecutor { _ in throw thrown }).forAccount(accountId)

        // The dock read's 404 falls back to the Ping read; anything else is thrown.
        assertSame(await failure {
            try await account.recordings.summarize(RecordingRef(bucketId: 1, recordingId: 7, eventType: "chat.line.created"))
        }, thrown)
    }

    func testCreateWithMentionsPassesTheExecutorsInstanceThrough() async throws {
        let thrown = AppError()
        let executor = TestExecutor { _ in throw thrown }
        let account = try makeExecutorClient(executor).forAccount(accountId)

        assertSame(await failure {
            try await account.comments.createWithMentions(recordingId: 7, content: "hi", mentions: [42])
        }, thrown)
        XCTAssertEqual(executor.requests.map(\.method), ["GET"], "nothing posted after a failed person read")
    }
}
