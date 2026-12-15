import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// SPEC §6 `RETRY_AFTER_CEILING_SECONDS`: a Retry-After up to the ceiling is
/// waited out; past it the response comes back as its error, carrying the
/// server's value, with no sleep, no resend and no onRetry.
final class RetryAfterCeilingTests: XCTestCase {
    private static let accountId = "999999999"
    private static let hop1URL = "https://3.basecampapi.com/999999999/attachments/abc/download/file.txt"

    private final class RetryLog: BasecampHooks, @unchecked Sendable {
        private let lock = NSLock()
        private var _delays: [TimeInterval] = []
        var delays: [TimeInterval] { lock.withLock { _delays } }
        func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) {
            lock.withLock { _delays.append(delaySeconds) }
        }
    }

    /// Every response is `status` with `Retry-After: retryAfter`.
    private static func answering(_ status: Int, retryAfter: String) -> MockTransport {
        MockTransport { request in
            (Data(#"{"error":"busy"}"#.utf8), makeHTTPResponse(
                url: request.url!.absoluteString, statusCode: status,
                headers: ["Content-Type": "application/json", "Retry-After": retryAfter]))
        }
    }

    /// Awaits `task`, cancelling it after `seconds`: code that waits out the
    /// header ends in a CancellationError here instead of hanging the suite.
    private func outcome(of task: Task<Void, any Error>, within seconds: UInt64 = 5) async -> (any Error)? {
        let watchdog = Task {
            try await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            task.cancel()
        }
        defer { watchdog.cancel() }
        if case .failure(let error) = await task.result { return error }
        return nil
    }

    /// A projects GET answered by `status` with `retryAfter`: the error it
    /// ends in and the requests it sent.
    private func listProjects(_ status: Int, retryAfter: String, hooks: RetryLog = RetryLog())
        async -> (error: (any Error)?, requests: Int, elapsed: TimeInterval)
    {
        let transport = Self.answering(status, retryAfter: retryAfter)
        let account = makeTestClient(transport: transport, enableRetry: true, hooks: hooks)
            .forAccount(Self.accountId)
        let start = CFAbsoluteTimeGetCurrent()
        let error = await outcome(of: Task { _ = try await account.projects.list() })
        return (error, transport.requests.count, CFAbsoluteTimeGetCurrent() - start)
    }

    func testRetryAfterCeilingIsSixtySeconds() {
        XCTAssertEqual(BasecampError.retryAfterCeilingSeconds, 60)
    }

    func testA429PastTheCeilingIsTheRateLimitErrorAtOnce() async {
        let log = RetryLog()
        let (error, requests, elapsed) = await listProjects(429, retryAfter: "86400", hooks: log)

        guard case .rateLimit? = error as? BasecampError else { return XCTFail("expected rateLimit, got \(String(describing: error))") }
        XCTAssertEqual((error as? BasecampError)?.retryAfterSeconds, 86400)
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(log.delays, [], "no retry happens, so onRetry must not fire")
        XCTAssertLessThan(elapsed, 5)
    }

    func testA503PastTheCeilingIsTheApiErrorAtOnce() async {
        let (error, requests, _) = await listProjects(503, retryAfter: "86400")

        guard case .api? = error as? BasecampError else { return XCTFail("expected api, got \(String(describing: error))") }
        XCTAssertEqual((error as? BasecampError)?.retryAfterSeconds, 86400)
        XCTAssertEqual(requests, 1)
    }

    func testASaturatedDeltaIsNotWaitedOut() async {
        for value in ["99999999999", "1234567890123456789012345"] {
            let (error, requests, _) = await listProjects(429, retryAfter: value)

            guard case .rateLimit? = error as? BasecampError else { return XCTFail("\(value): expected rateLimit, got \(String(describing: error))") }
            XCTAssertEqual((error as? BasecampError)?.retryAfterSeconds, BasecampError.maxRetryAfterSeconds, value)
            XCTAssertEqual(requests, 1, value)
        }
    }

    func testAFarFutureDateIsNotWaitedOut() async {
        let (error, requests, _) = await listProjects(429, retryAfter: "Fri, 31 Dec 9999 23:59:59 GMT")

        guard case .rateLimit? = error as? BasecampError else { return XCTFail("expected rateLimit, got \(String(describing: error))") }
        XCTAssertEqual((error as? BasecampError)?.retryAfterSeconds, BasecampError.maxRetryAfterSeconds)
        XCTAssertEqual(requests, 1)
    }

    func testSixtySecondsIsWaitedOut() async throws {
        let log = RetryLog()
        let transport = Self.answering(429, retryAfter: "60")
        let account = makeTestClient(transport: transport, enableRetry: true, hooks: log)
            .forAccount(Self.accountId)
        let task = Task { _ = try await account.projects.list() }

        // Bounded wait for the retry to be announced, then cancel its sleep.
        var waited = 0
        while log.delays.isEmpty, waited < 5_000 {
            try await Task.sleep(nanoseconds: 1_000_000)
            waited += 1
        }
        task.cancel()
        let error = await task.result

        XCTAssertEqual(log.delays, [60], "a Retry-After of 60 is at the ceiling and is waited")
        XCTAssertEqual(transport.requests.count, 1)
        if case .failure(let error) = error {
            XCTAssertTrue(error is CancellationError, "expected the cancelled wait, got \(error)")
        } else {
            XCTFail("expected the cancelled wait")
        }
    }

    func testSixtyOneSecondsIsNotWaitedOut() async {
        let log = RetryLog()
        let (error, requests, _) = await listProjects(429, retryAfter: "61", hooks: log)

        guard case .rateLimit? = error as? BasecampError else { return XCTFail("expected rateLimit, got \(String(describing: error))") }
        XCTAssertEqual((error as? BasecampError)?.retryAfterSeconds, 61)
        XCTAssertEqual(requests, 1)
        XCTAssertEqual(log.delays, [])
    }

    func testDownloadHopOnePastTheCeilingIsTheErrorAtOnce() async {
        let log = RetryLog()
        let transport = Self.answering(429, retryAfter: "86400")
        let account = makeTestAccountClient(transport: transport, enableRetry: true, hooks: log)
        let url = Self.hop1URL
        let error = await outcome(of: Task { _ = try await account.downloadURL(url) })

        guard case .rateLimit? = error as? BasecampError else { return XCTFail("expected rateLimit, got \(String(describing: error))") }
        XCTAssertEqual((error as? BasecampError)?.retryAfterSeconds, 86400)
        XCTAssertEqual(transport.requests.count, 1)
        XCTAssertEqual(log.delays, [])
    }

    func testDefaultExecutorPastTheCeilingAnswersAtOnce() async throws {
        let transport = Self.answering(503, retryAfter: "86400")
        let executor = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: transport)
        let request = ExecutorRequest(
            operation: OperationInfo(service: "Projects", operation: "ListProjects", resourceType: "project", isMutation: false),
            method: "GET", url: URL(string: "https://3.basecampapi.com/999999999/projects.json")!,
            idempotent: true,
            retryPolicy: RetryConfig(maxAttempts: 3, baseDelayMs: 1, backoff: .constant, retryOn: [429, 503]))
        let task = Task { () -> ExecutorResponse in try await executor.execute(request) }
        let watchdog = Task {
            try await Task.sleep(nanoseconds: 5_000_000_000)
            task.cancel()
        }
        defer { watchdog.cancel() }

        let response = try await task.value
        XCTAssertEqual(response.status, 503)
        XCTAssertEqual(transport.requests.count, 1)
    }
}
