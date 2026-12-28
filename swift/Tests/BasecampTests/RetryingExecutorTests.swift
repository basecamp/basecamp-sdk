import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampExecutorConformance

/// The sleeps a retrying executor asked for, in order, taken at once.
private final class Sleeps: @unchecked Sendable {
    private let lock = NSLock()
    private var _seconds: [TimeInterval] = []
    var seconds: [TimeInterval] { lock.withLock { _seconds } }
    var sleep: @Sendable (TimeInterval) async throws -> Void {
        { [self] seconds in lock.withLock { _seconds.append(seconds) } }
    }
}

/// An app error the default predicate knows nothing about.
private struct AppOffline: Error {}

/// A store that stages walks, recording the calls it gets.
private final class StagingExecutor: RequestExecutor, PageWalkStaging, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls: [String] = []
    var calls: [String] { lock.withLock { _calls } }
    private let response: ExecutorResponse
    init(answering response: ExecutorResponse = ExecutorResponse(status: 200)) { self.response = response }
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse { response }
    func beginWalk(_ id: String) async { lock.withLock { _calls.append("begin:\(id)") } }
    func finishWalk(_ id: String, commit: Bool) async { lock.withLock { _calls.append("finish:\(id):\(commit)") } }
}

private let projectBody = Data("""
{"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
"updated_at": "2025-01-01T00:00:00Z", "name": "One", \
"url": "https://3.basecampapi.com/999999999/projects/1.json", \
"app_url": "https://3.basecamp.com/999999999/projects/1", "people": {"team": {"count": 0, "sample": []}}}
""".utf8)

final class RetryingExecutorTests: XCTestCase {
    private let accountId = "999999999"

    /// Answers each request with the next of `statuses`, the last one after
    /// they run out.
    private func scripted(_ statuses: [Int], headers: [String: String] = [:]) -> TestExecutor {
        let counter = Counter()
        return TestExecutor { _ in
            let index = counter.next()
            let status = statuses[min(index, statuses.count - 1)]
            return ExecutorResponse(
                status: status, headers: status == 200 ? ["Content-Type": "application/json"] : headers,
                body: status == 200 ? projectBody : Data())
        }
    }

    private func retrying(
        _ inner: any RequestExecutor, sleeps: Sleeps, maxDelay: TimeInterval = .infinity,
        isRetryable: @escaping @Sendable (any Error) -> Bool = ExecutorRetry.isNetworkFailure
    ) -> any RequestExecutor {
        RetryingExecutor(core: RetryingExecutorCore(
            inner: inner, maxDelay: maxDelay, isRetryable: isRetryable, sleep: sleeps.sleep))
    }

    // MARK: - Statuses

    func testAStatusInRetryOnIsResentUntilItSucceeds() async throws {
        let inner = scripted([503, 429, 200])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        let project = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(project.id, 1)
        XCTAssertEqual(inner.count, 3)
        XCTAssertEqual(sleeps.seconds.count, 2)
        XCTAssertTrue(inner.requests.allSatisfy { $0.retryPolicy.maxAttempts == 1 },
                      "each attempt is one send for the executor beneath")
        XCTAssertTrue(inner.requests.allSatisfy {
            $0.retryPolicy.retryOn.contains(503) && $0.retryPolicy.baseDelayMs == 1000
        }, "only the attempt count changes beneath")
    }

    func testTheBackoffDoublesFromTheBaseWithJitter() async throws {
        let inner = scripted([503, 503, 200])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        let (first, second) = (sleeps.seconds[0], sleeps.seconds[1])
        XCTAssertTrue((1.0...1.1).contains(first), "\(first)")
        XCTAssertTrue((2.0...2.1).contains(second), "\(second)")
    }

    func testRetryAfterReplacesTheBackoff() async throws {
        let inner = scripted([503, 200], headers: ["Retry-After": "7"])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(sleeps.seconds, [7])
    }

    // MARK: - maxDelay

    func testARetryAfterOverMaxDelayReturnsTheResponseAtOnce() async throws {
        let inner = scripted([429, 200], headers: ["Retry-After": "11"])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps, maxDelay: 10))

        do {
            _ = try await client.forAccount(accountId).projects.get(projectId: 1)
            XCTFail("expected the 429")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 429)
            XCTAssertEqual(error.retryAfterSeconds, 11, "the caller can still read the wait")
        }
        XCTAssertEqual(inner.count, 1)
        XCTAssertEqual(sleeps.seconds, [])
    }

    func testARetryAfterOfMaxDelayIsWaitedInFull() async throws {
        let inner = scripted([429, 200], headers: ["Retry-After": "10"])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps, maxDelay: 10))

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(sleeps.seconds, [10])
        XCTAssertEqual(inner.count, 2)
    }

    func testWithoutMaxDelayAnyRetryAfterIsWaited() async throws {
        let inner = scripted([429, 200], headers: ["Retry-After": "86401"])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(sleeps.seconds, [86401])
    }

    /// GetProject backs off about 1 s, then about 2 s.
    func testMaxDelayBoundsTheBackoffToo() async throws {
        let refused = scripted([503])
        let refusedSleeps = Sleeps()
        let client = try makeExecutorClient(retrying(refused, sleeps: refusedSleeps, maxDelay: 1.5))
        do {
            _ = try await client.forAccount(accountId).projects.get(projectId: 1)
            XCTFail("expected the 503")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 503)
        }
        XCTAssertEqual(refused.count, 2)
        XCTAssertEqual(refusedSleeps.seconds.count, 1)

        let offline = TestExecutor { _ in throw URLError(.notConnectedToInternet) }
        let offlineSleeps = Sleeps()
        do {
            _ = try await makeExecutorClient(retrying(offline, sleeps: offlineSleeps, maxDelay: 0.5))
                .forAccount(accountId).projects.get(projectId: 1)
            XCTFail("expected the network error")
        } catch {}
        XCTAssertEqual(offline.count, 1)
        XCTAssertEqual(offlineSleeps.seconds, [])
    }

    /// The public call, real sleeps, with and without a staging executor.
    func testThePublicCallPassesMaxDelayOn() async throws {
        let inner = scripted([429, 200], headers: ["Retry-After": "60"])
        let staging = StagingExecutor(answering: ExecutorResponse(status: 429, headers: ["Retry-After": "60"]))
        let request = ExecutorRequest(
            operation: OperationInfo(service: "Projects", operation: "GetProject", resourceType: "project",
                                     isMutation: false, projectId: nil, resourceId: nil),
            method: "GET", url: URL(string: "https://3.basecampapi.com/1/projects/1.json")!, idempotent: true,
            retryPolicy: RetryConfig(maxAttempts: 3, baseDelayMs: 1000, backoff: .exponential, retryOn: [429]))
        let started = Date()

        for executor in [inner.retrying(maxDelay: 10), staging.retrying(maxDelay: 10) { _ in true }] {
            let response = try await executor.execute(request)
            XCTAssertEqual(response.status, 429)
        }

        XCTAssertEqual(inner.count, 1)
        XCTAssertLessThan(Date().timeIntervalSince(started), 30)
    }

    func testTheLastAttemptsAnswerIsReturned() async throws {
        let inner = scripted([503])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        do {
            _ = try await client.forAccount(accountId).projects.get(projectId: 1)
            XCTFail("expected the 503")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 503)
        }
        XCTAssertEqual(inner.count, 3, "GetProject allows three attempts")
    }

    func testAStatusOutsideRetryOnIsReturnedAtOnce() async throws {
        for status in [500, 502, 504, 404, 422] {
            let inner = scripted([status, 200])
            let sleeps = Sleeps()
            let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

            do {
                _ = try await client.forAccount(accountId).projects.get(projectId: 1)
                XCTFail("expected the \(status)")
            } catch let error as BasecampError {
                XCTAssertEqual(error.httpStatusCode, status)
            }
            XCTAssertEqual(inner.count, 1, "\(status)")
            XCTAssertEqual(sleeps.seconds, [])
        }
    }

    func testANonIdempotentRequestIsSentOnce() async throws {
        let inner = scripted([503, 200])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        do {
            _ = try await client.forAccount(accountId).comments.create(
                recordingId: 7, req: CreateCommentRequest(content: "hi"))
            XCTFail("expected the 503")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 503)
        }
        XCTAssertEqual(inner.count, 1)
    }

    func testAHandBuiltRequestThatIsNotIdempotentIsSentOnceWhateverItsPolicy() async throws {
        let inner = scripted([503, 200])
        let sleeps = Sleeps()
        let request = ExecutorRequest(
            operation: OperationInfo(service: "Comments", operation: "CreateComment", resourceType: "comment",
                                     isMutation: true, projectId: nil, resourceId: nil),
            method: "POST", url: URL(string: "https://3.basecampapi.com/1/recordings/7/comments.json")!,
            idempotent: false,
            retryPolicy: RetryConfig(maxAttempts: 5, baseDelayMs: 1, backoff: .constant, retryOn: [503]))

        let response = try await retrying(inner, sleeps: sleeps).execute(request)

        XCTAssertEqual(response.status, 503)
        XCTAssertEqual(inner.count, 1)
    }

    func testTheClientsRetrySwitchReachesThePolicy() async throws {
        let inner = scripted([503, 200])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps), enableRetry: false)

        do {
            _ = try await client.forAccount(accountId).projects.get(projectId: 1)
            XCTFail("expected the 503")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 503)
        }
        XCTAssertEqual(inner.count, 1)
    }

    func testAnOnlyIfCached504IsNotResent() async throws {
        let inner = scripted([504])
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        do {
            _ = try await client.forAccount(accountId).projects.get(
                projectId: 1, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected a cache miss")
        } catch BasecampError.cacheMiss {}
        XCTAssertEqual(inner.count, 1)
    }

    // SPEC §13 "Idempotency Keys": the DefaultExecutor beneath gets one
    // attempt per send, so this loop resends a keyed POST's in-progress 409
    // as the DefaultExecutor alone would: same key, Retry-After honoured.
    func testAnInProgress409ToAKeyedPOSTIsResentUnderTheSameKeyAfterRetryAfter() async throws {
        let counter = Counter()
        let transport = MockTransport { request in
            let index = counter.next()
            let honoured = ["Content-Type": "application/json", "Idempotency-Key-Honored": "?1"]
            if index == 0 {
                return (projectBody, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: honoured)!)
            }
            if index == 1 {
                return (Data(#"{"error": "busy", "code": "idempotency_in_progress"}"#.utf8), HTTPURLResponse(
                    url: request.url!, statusCode: 409, httpVersion: "HTTP/1.1",
                    headerFields: honoured.merging(["Retry-After": "7"]) { $1 })!)
            }
            return (projectBody, HTTPURLResponse(url: request.url!, statusCode: 201, httpVersion: "HTTP/1.1", headerFields: honoured)!)
        }
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true), transport: transport)
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))
        let projects = client.forAccount(accountId).projects
        _ = try await projects.get(projectId: 1)

        _ = try await projects.create(req: CreateProjectRequest(name: "a"))

        let posts = transport.requests.filter { $0.request.httpMethod == "POST" }
        XCTAssertEqual(posts.count, 2, "the in-progress 409 was resent once")
        let keys = posts.map { $0.request.value(forHTTPHeaderField: "Idempotency-Key") }
        XCTAssertNotNil(keys[0])
        XCTAssertEqual(keys[0], keys[1], "under the same key")
        XCTAssertEqual(sleeps.seconds, [7], "after its Retry-After")
    }

    // SPEC §13: a configure that touches the key ends the call, even under a
    // predicate that would resend anything and a hook that touches it once.
    func testAUsageRefusalIsNeverResentWhateverThePredicateSays() async throws {
        let transport = MockTransport { request in
            (projectBody, HTTPURLResponse(url: request.url!, statusCode: 201, httpVersion: "HTTP/1.1", headerFields: nil)!)
        }
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "t",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: true), transport: transport)
        let calls = Counter()
        let request = ExecutorRequest(
            operation: OperationInfo(service: "Projects", operation: "CreateProject", resourceType: "project",
                                     isMutation: true, projectId: nil, resourceId: nil),
            method: "POST", url: URL(string: "https://3.basecampapi.com/1/projects.json")!,
            headers: ["Idempotency-Key": "\"minted\""],
            idempotent: true,
            requestOptions: RequestOptions(configure: { request in
                if calls.next() == 0 { request.setValue(nil, forHTTPHeaderField: "Idempotency-Key") }
            }),
            retryPolicy: RetryConfig(maxAttempts: 3, baseDelayMs: 1, backoff: .constant, retryOn: [503]))

        do {
            _ = try await retrying(inner, sleeps: Sleeps(), isRetryable: { _ in true }).execute(request)
            XCTFail("expected the usage refusal")
        } catch BasecampError.usage {}
        XCTAssertEqual(transport.requests.count, 0, "nothing was sent")
    }

    func testAnInProgress409ToAnUnkeyedPOSTIsReturned() async throws {
        let inner = TestExecutor { _ in
            ExecutorResponse(status: 409, body: Data(#"{"code": "idempotency_in_progress"}"#.utf8))
        }
        let sleeps = Sleeps()
        let request = ExecutorRequest(
            operation: OperationInfo(service: "Projects", operation: "CreateProject", resourceType: "project",
                                     isMutation: true, projectId: nil, resourceId: nil),
            method: "POST", url: URL(string: "https://3.basecampapi.com/1/projects.json")!,
            idempotent: true,
            retryPolicy: RetryConfig(maxAttempts: 3, baseDelayMs: 1, backoff: .constant, retryOn: [503]))

        let response = try await retrying(inner, sleeps: sleeps).execute(request)

        XCTAssertEqual(response.status, 409)
        XCTAssertEqual(inner.count, 1, "a POST with no key has no first attempt still running")
    }

    // MARK: - Thrown errors

    func testAConnectionFailureIsResent() async throws {
        let counter = Counter()
        let inner = TestExecutor { _ in
            if counter.next() == 0 { throw URLError(.networkConnectionLost) }
            return ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: projectBody)
        }
        let sleeps = Sleeps()
        let client = try makeExecutorClient(retrying(inner, sleeps: sleeps))

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(inner.count, 2)
        XCTAssertEqual(sleeps.seconds.count, 1)
        XCTAssertTrue((1.0...1.1).contains(sleeps.seconds[0]), "no Retry-After on a thrown error")
    }

    func testTheSDKsNetworkErrorIsResent() async throws {
        let counter = Counter()
        let inner = TestExecutor { _ in
            if counter.next() == 0 { throw BasecampError.network(message: "reset", cause: nil) }
            return ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: projectBody)
        }
        let client = try makeExecutorClient(retrying(inner, sleeps: Sleeps()))

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(inner.count, 2)
    }

    func testOtherErrorsAreThrownAtOnce() async throws {
        let errors: [any Error] = [
            AppOffline(), ExecutorError.timedOut, ExecutorError.cacheMiss, CancellationError(),
            URLError(.cancelled), BasecampError.network(message: "cancelled", cause: CancellationError()),
            BasecampError.auth(message: "no", hint: nil, requestId: nil),
        ]
        for thrown in errors {
            let inner = TestExecutor { _ in throw thrown }
            let sleeps = Sleeps()
            let request = ExecutorRequest(
                operation: OperationInfo(service: "Projects", operation: "GetProject", resourceType: "project",
                                         isMutation: false, projectId: nil, resourceId: nil),
                method: "GET", url: URL(string: "https://3.basecampapi.com/1/projects/1.json")!, idempotent: true)

            do {
                _ = try await retrying(inner, sleeps: sleeps).execute(request)
                XCTFail("expected \(thrown)")
            } catch {
                XCTAssertEqual(String(describing: error), String(describing: thrown))
            }
            XCTAssertEqual(inner.count, 1, "\(thrown)")
        }
    }

    func testAnAppPredicateDecidesWhichOfItsErrorsAreResent() async throws {
        let counter = Counter()
        let inner = TestExecutor { _ in
            if counter.next() == 0 { throw AppOffline() }
            return ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: projectBody)
        }
        let client = try makeExecutorClient(retrying(inner, sleeps: Sleeps()) { $0 is AppOffline })

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(inner.count, 2)
    }

    func testACacheOnlyReadIsNeverResent() async throws {
        let inner = TestExecutor { _ in throw URLError(.notConnectedToInternet) }
        let client = try makeExecutorClient(retrying(inner, sleeps: Sleeps()))

        do {
            _ = try await client.forAccount(accountId).projects.get(
                projectId: 1, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected the error")
        } catch {}
        XCTAssertEqual(inner.count, 1)
    }

    func testCancellingTheSleepEndsTheCall() async throws {
        let inner = scripted([503], headers: ["Retry-After": "30"])
        let executor = inner.retrying(maxDelay: 30)
        let account = accountId
        let task = Task {
            try await makeExecutorClient(executor).forAccount(account).projects.get(projectId: 1)
        }
        while inner.count == 0 { await Task.yield() }
        let started = Date()

        task.cancel()

        do {
            _ = try await task.value
            XCTFail("expected cancellation")
        } catch is CancellationError {}
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
        XCTAssertEqual(inner.count, 1)
    }

    // MARK: - Over the default executor, and the seam

    func testOverTheDefaultExecutorEachAttemptIsOneSend() async throws {
        let counter = Counter()
        let transport = MockTransport { request in
            let status = counter.next() < 2 ? 503 : 200
            return (status == 200 ? projectBody : Data(), makeHTTPResponse(
                url: request.url!.absoluteString, statusCode: status, headers: ["Content-Type": "application/json"]))
        }
        let inner = DefaultExecutor(accessToken: "token", userAgent: "test-suite", transport: transport)
        let executor = RetryingExecutor(core: RetryingExecutorCore(
            inner: inner, isRetryable: ExecutorRetry.isNetworkFailure, sleep: Sleeps().sleep))
        let client = try makeExecutorClient(executor)

        _ = try await client.forAccount(accountId).projects.get(projectId: 1)

        XCTAssertEqual(transport.requests.count, 3, "three attempts, not three of three")
    }

    func testItForwardsPageWalkStagingOnlyWhenTheExecutorStages() async throws {
        let staging = StagingExecutor()
        let wrapped = try XCTUnwrap(staging.retrying() as? any PageWalkStaging)
        await wrapped.beginWalk("w")
        await wrapped.finishWalk("w", commit: true)
        XCTAssertEqual(staging.calls, ["begin:w", "finish:w:true"])

        XCTAssertNil(TestExecutor(status: 200).retrying() as? any PageWalkStaging)
    }

    func testItPassesTheConformanceSuiteOverTheDefaultExecutor() async throws {
        let report = await ExecutorConformance.run(
            DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance").retrying())
        XCTAssertEqual(report.cases.map(\.name), ExecutorConformance.caseNames)
        XCTAssertTrue(report.passed, report.description)
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    /// The count before this call.
    func next() -> Int { lock.withLock { defer { value += 1 }; return value } }
}
