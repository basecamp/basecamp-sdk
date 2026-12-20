import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampExecutorConformance

private final class HookLog: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var _events: [String] = []
    private var _fromCache: [Bool] = []
    var events: [String] { lock.withLock { _events } }
    /// Each onRequestEnd's fromCache, in order.
    var fromCache: [Bool] { lock.withLock { _fromCache } }
    private func add(_ event: String) { lock.withLock { _events.append(event) } }

    func onOperationStart(_ info: OperationInfo) { add("opStart") }
    func onOperationEnd(_ info: OperationInfo, result: OperationResult) { add("opEnd") }
    func onRequestStart(_ info: RequestInfo) { add("reqStart:\(info.attempt):\(info.url)") }
    func onRequestEnd(_ info: RequestInfo, result: RequestResult) {
        lock.withLock { _fromCache.append(result.fromCache) }
        add("reqEnd:\(result.statusCode)")
    }
    func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) { add("retry") }
}

private func projectsFixture() throws -> Data {
    Data("""
    [{"id": 1, "status": "active", "created_at": "2025-01-01T00:00:00Z", \
    "updated_at": "2025-01-01T00:00:00Z", "name": "One", \
    "url": "https://3.basecampapi.com/999999999/projects/1.json", \
    "app_url": "https://3.basecamp.com/999999999/projects/1"}]
    """.utf8)
}

private let json = ["Content-Type": "application/json"]

final class ExecutorTests: XCTestCase {
    private let accountId = "999999999"

    // MARK: - What the executor is handed

    func testTheExecutorGetsTheRequestAsTheSDKBuiltItWithNoCredential() async throws {
        let body = try projectsFixture()
        let executor = TestExecutor(status: 200, headers: json, body: body)
        let client = try makeExecutorClient(executor)

        _ = try await client.forAccount(accountId).projects.list(
            requestOptions: RequestOptions(headers: ["X-Caller": "one"]))

        let request = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(executor.count, 1)
        XCTAssertEqual(request.method, "GET")
        XCTAssertEqual(request.url.absoluteString, "https://3.basecampapi.com/\(accountId)/projects.json")
        XCTAssertEqual(request.operation.operation, "ListProjects")
        XCTAssertTrue(request.idempotent)
        XCTAssertNil(request.body)
        XCTAssertEqual(request.header("User-Agent"), "test-suite")
        XCTAssertEqual(request.header("X-Caller"), "one")
        XCTAssertEqual(request.header("Accept"), "application/json")
        XCTAssertNil(request.header("Authorization"), "the executor owns auth")
        XCTAssertEqual(request.requestOptions.headers["X-Caller"], "one")
    }

    func testAMutationIsHandedItsBodyAndIsNotIdempotent() async throws {
        let executor = TestExecutor(status: 503, headers: ["Retry-After": "1"])
        let client = try makeExecutorClient(executor)

        do {
            _ = try await client.forAccount(accountId).comments.create(
                recordingId: 7, req: CreateCommentRequest(content: "hi"))
            XCTFail("expected the 503")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 503)
        }
        let request = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(executor.count, 1)
        XCTAssertEqual(request.method, "POST")
        XCTAssertFalse(request.idempotent)
        XCTAssertEqual(request.header("Content-Type"), "application/json")
        let sent = try XCTUnwrap(request.body?.readAll())
        XCTAssertEqual(try JSONSerialization.jsonObject(with: sent) as? [String: String], ["content": "hi"])
    }

    // MARK: - One execute per call (mutation-checked)

    func testA503GetIsExecutedOnceAndNotRetried() async throws {
        let log = HookLog()
        let executor = TestExecutor(status: 503, headers: ["Retry-After": "1"], body: Data(#"{"error":"down"}"#.utf8))
        let client = try makeExecutorClient(executor, enableRetry: true, hooks: log)

        do {
            _ = try await client.forAccount(accountId).projects.list()
            XCTFail("expected the 503")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 503)
        }
        XCTAssertEqual(executor.count, 1, "the executor owns retry")
        XCTAssertFalse(log.events.contains("retry"), "onRetry never fires on an app executor")
    }

    func testA401IsExecutedOnceAndSurfacesAsAuth() async throws {
        let executor = TestExecutor(status: 401, headers: json, body: Data(#"{"error":"expired"}"#.utf8))
        let client = try makeExecutorClient(executor)

        do {
            _ = try await client.forAccount(accountId).projects.list()
            XCTFail("expected the 401")
        } catch let error as BasecampError {
            guard case .auth = error else { return XCTFail("expected auth, got \(error)") }
        }
        XCTAssertEqual(executor.count, 1, "no refresh-and-replay: the executor owns auth")
    }

    func testAThrownTransportErrorIsExecutedOnceAndSurfacesAsThrown() async throws {
        // SPEC §13 "The executor's own errors are the app's": not wrapped as
        // network, and not projected (the URL stays as the executor wrote it).
        let failingURL = URL(string: "https://3.basecampapi.com/\(accountId)/projects.json?app=query")!
        let executor = TestExecutor { _ in
            throw URLError(.notConnectedToInternet, userInfo: [NSURLErrorFailingURLErrorKey: failingURL])
        }
        let client = try makeExecutorClient(executor, enableRetry: true)

        do {
            _ = try await client.forAccount(accountId).projects.list()
            XCTFail("expected the executor's error")
        } catch let error as URLError {
            XCTAssertEqual(error.code, .notConnectedToInternet)
            XCTAssertEqual(error.failingURL, failingURL)
        }
        XCTAssertEqual(executor.count, 1)
    }

    func testAPutAnswered503IsExecutedOnce() async throws {
        let executor = TestExecutor(status: 503, headers: ["Retry-After": "1"])
        let client = try makeExecutorClient(executor, enableRetry: true)

        do {
            _ = try await client.forAccount(accountId).comments.update(
                commentId: 1, req: UpdateCommentRequest(content: "x"))
            XCTFail("expected the 503")
        } catch is BasecampError {}
        XCTAssertEqual(executor.count, 1)
        XCTAssertEqual(executor.requests.first?.method, "PUT")
    }

    func testHooksFireOncePerExecuteAtAttemptOne() async throws {
        let log = HookLog()
        let executor = TestExecutor(status: 200, headers: json, body: try projectsFixture())
        let client = try makeExecutorClient(executor, hooks: log)

        _ = try await client.forAccount(accountId).projects.list()

        XCTAssertEqual(log.events, [
            "opStart",
            "reqStart:1:https://3.basecampapi.com/\(accountId)/projects.json",
            "reqEnd:200",
            "opEnd",
        ])
    }

    func testAFailedVoidCallEndsItsOperationOnce() async throws {
        let log = HookLog()
        let executor = TestExecutor(status: 500)
        let client = try makeExecutorClient(executor, hooks: log)

        do {
            try await client.forAccount(accountId).recordings.trash(recordingId: 1)
            XCTFail("expected the 500")
        } catch is BasecampError {}
        XCTAssertEqual(log.events.filter { $0 == "opEnd" }.count, 1)
    }

    // MARK: - Refusals

    func testConfigureIsRefusedBeforeExecute() async throws {
        let executor = TestExecutor(status: 200, headers: json, body: try projectsFixture())
        let client = try makeExecutorClient(executor)

        do {
            _ = try await client.forAccount(accountId).projects.list(
                requestOptions: RequestOptions(configure: { $0.timeoutInterval = 1 }))
            XCTFail("expected usage")
        } catch let error as BasecampError {
            guard case .usage(let message, _) = error else { return XCTFail("expected usage, got \(error)") }
            XCTAssertTrue(message.contains("configure"), message)
        }
        XCTAssertEqual(executor.count, 0)
    }

    func testAForbiddenCallerHeaderIsRefusedBeforeExecute() async throws {
        let executor = TestExecutor(status: 200, headers: json, body: try projectsFixture())
        let client = try makeExecutorClient(executor)

        do {
            _ = try await client.forAccount(accountId).projects.list(
                requestOptions: RequestOptions(headers: ["Authorization": "Bearer nope"]))
            XCTFail("expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("expected usage, got \(error)") }
        }
        XCTAssertEqual(executor.count, 0)
    }

    func testAnExecutorClientRefusesTheSDKCache() {
        XCTAssertThrowsError(try BasecampClient(
            executor: TestExecutor(status: 200), userAgent: "test-suite",
            config: BasecampConfig(enableCache: true))
        ) { error in
            guard case .usage(let message, _)? = error as? BasecampError else {
                return XCTFail("expected usage, got \(error)")
            }
            XCTAssertTrue(message.lowercased().contains("cache"), message)
        }
    }

    // MARK: - Pagination and download

    func testEachPageIsOneExecuteAndPagesStayOnTheAPIOrigin() async throws {
        let body = try projectsFixture()
        let next = "https://3.basecampapi.com/\(accountId)/projects.json?page=2"
        let executor = TestExecutor { request in
            request.url.query == nil
                ? ExecutorResponse(status: 200, headers: json.merging(["Link": "<\(next)>; rel=\"next\""]) { a, _ in a }, body: body)
                : ExecutorResponse(status: 200, headers: json, body: body)
        }
        let client = try makeExecutorClient(executor)

        _ = try await client.forAccount(accountId).projects.list(requestOptions: tracedOptions)

        XCTAssertEqual(executor.requests.map(\.url.absoluteString), [
            "https://3.basecampapi.com/\(accountId)/projects.json", next,
        ])
        XCTAssertTrue(allTraced(executor.requests), "the page requests carry the call's options too")

        let hostile = TestExecutor { _ in
            ExecutorResponse(status: 200, headers: json.merging(
                ["Link": "<https://evil.example.com/projects.json?page=2>; rel=\"next\""]) { a, _ in a }, body: body)
        }
        do {
            _ = try await makeExecutorClient(hostile).forAccount(accountId).projects.list()
            XCTFail("expected the cross-origin next link to be refused")
        } catch is BasecampError {}
        XCTAssertEqual(hostile.count, 1)
    }

    func testDownloadHopOneGoesThroughTheExecutorAndHopTwoGoesBare() async throws {
        let signed = "https://storage.example.com/blob?sig=secret-signature"
        let executor = TestExecutor(status: 302, headers: ["Location": signed])
        let storage = MockTransport(statusCode: 200, data: Data("file".utf8), headers: ["Content-Type": "text/plain"])
        let client = try makeExecutorClient(executor, signedDownloadTransport: storage)

        let result = try await client.forAccount(accountId).downloadURL(
            "https://3.basecampapi.com/\(accountId)/blobs/abc/download/report.txt")

        XCTAssertEqual(result.body, Data("file".utf8))
        XCTAssertEqual(executor.count, 1)
        let hop1 = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(hop1.url.path, "/\(accountId)/blobs/abc/download/report.txt")
        XCTAssertNil(hop1.header("Authorization"))
        XCTAssertEqual(storage.requests.count, 1)
        let hop2 = try XCTUnwrap(storage.requests.first)
        XCTAssertEqual(hop2.request.url?.absoluteString, signed)
        XCTAssertNil(hop2.request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertFalse(hop2.followsRedirects)
    }

    // MARK: - Error mapping

    func testExecutorErrorsMapToTheTaxonomy() async throws {
        func outcome(_ thrown: any Error) async throws -> any Error {
            let client = try makeExecutorClient(TestExecutor { _ in throw thrown })
            do {
                _ = try await client.forAccount(accountId).projects.list()
            } catch {
                return error
            }
            XCTFail("expected \(thrown) to fail the call")
            return CancellationError()
        }

        let miss = try await outcome(ExecutorError.cacheMiss)
        guard case .cacheMiss(_, let status)? = miss as? BasecampError else { return XCTFail("got \(miss)") }
        XCTAssertNil(status)
        XCTAssertEqual((miss as? BasecampError)?.exitCode, 11)
        XCTAssertEqual((miss as? BasecampError)?.isRetryable, false)

        let timeout = try await outcome(ExecutorError.timedOut)
        guard case .network? = timeout as? BasecampError else { return XCTFail("got \(timeout)") }

        let cancelled = try await outcome(CancellationError())
        XCTAssertTrue(cancelled is CancellationError, "got \(cancelled)")
        let urlCancelled = try await outcome(URLError(.cancelled))
        XCTAssertTrue(urlCancelled is CancellationError, "got \(urlCancelled)")
    }

    func testA504AnsweringOnlyIfCachedIsACacheMiss() async throws {
        let executor = TestExecutor(status: 504)
        let client = try makeExecutorClient(executor)

        do {
            _ = try await client.forAccount(accountId).projects.list(
                requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected cacheMiss")
        } catch let error as BasecampError {
            guard case .cacheMiss(_, let status) = error else { return XCTFail("expected cacheMiss, got \(error)") }
            XCTAssertEqual(status, 504)
            XCTAssertEqual(error.httpStatusCode, 504)
        }
        XCTAssertEqual(executor.requests.first?.header("Cache-Control"), "only-if-cached")
    }

    func testLowercaseRetryAfterAndRequestIdAreRead() async throws {
        let executor = TestExecutor(status: 429, headers: ["retry-after": "7", "x-request-id": "abc"])
        do {
            _ = try await makeExecutorClient(executor).forAccount(accountId).projects.list()
            XCTFail("expected 429")
        } catch let error as BasecampError {
            guard case .rateLimit = error else { return XCTFail("expected rateLimit, got \(error)") }
            XCTAssertEqual(error.retryAfterSeconds, 7)
            XCTAssertEqual(error.requestId, "abc")
        }
    }

    // MARK: - Default path: only-if-cached and the cache policy header

    func testOnTheDefaultPathA504AnsweringOnlyIfCachedIsNotRetried() async throws {
        // A retry set that includes 504, so only the only-if-cached guard can
        // stop the retry; the control below shows the same set does retry.
        let retries504 = RetryConfig(maxAttempts: 3, baseDelayMs: 0, backoff: .constant, retryOn: [504])
        let url = "https://3.basecampapi.com/\(accountId)/projects.json"
        let transport = MockTransport(statusCode: 504)
        let client = makeTestClient(transport: transport, enableRetry: true)

        // performRequest maps the 504 itself, from the request as sent.
        do {
            _ = try await client.httpClient.performRequest(
                method: "GET", url: url, retryConfig: retries504, idempotent: true,
                requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected cacheMiss")
        } catch let error as BasecampError {
            guard case .cacheMiss(_, 504) = error else { return XCTFail("expected cacheMiss(504), got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 1, "the only-if-cached 504 is not retried")
        XCTAssertEqual(transport.requests.first?.request.value(forHTTPHeaderField: "Cache-Control"), "only-if-cached")

        let control = MockTransport(statusCode: 504)
        _ = try? await makeTestClient(transport: control, enableRetry: true).httpClient.performRequest(
            method: "GET", url: url, retryConfig: retries504, idempotent: true)
        XCTAssertEqual(control.requests.count, 3, "without only-if-cached the same retry set retries the 504")
    }

    func testOnTheDefaultPathAFollowUpPagesCannotLoadFromNetworkIsACacheMiss() async throws {
        let transport = MockTransport { request in
            guard request.url?.query?.contains("page=2") == true else {
                return (Data("[]".utf8), makeHTTPResponse(
                    url: request.url!.absoluteString,
                    headers: ["Link": "<https://3.basecampapi.com/999999999/projects.json?page=2>; rel=\"next\""]))
            }
            throw URLError(.cannotLoadFromNetwork)
        }
        let client = makeTestClient(transport: transport)

        do {
            _ = try await client.forAccount(accountId).projects.list(
                requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected cacheMiss")
        } catch let error as BasecampError {
            guard case .cacheMiss = error else { return XCTFail("expected cacheMiss, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 2)
    }

    func testAnExecutorsCannotLoadFromNetworkIsACacheMissOnlyForAnOnlyIfCachedRequest() {
        let refusal = URLError(.cannotLoadFromNetwork)
        guard case .cacheMiss? = HTTPClient.mapExecutorError(refusal, isDownload: false, onlyIfCached: true) as? BasecampError
        else { return XCTFail("only-if-cached: expected cacheMiss") }
        XCTAssertEqual(
            (HTTPClient.mapExecutorError(refusal, isDownload: false) as? URLError)?.code, .cannotLoadFromNetwork,
            "a network read: the executor's own error, as thrown")
    }

    func testAnExecutorsBasecampErrorPassesThroughOnADownload() {
        let usage = BasecampError.usage(message: "refused", hint: nil)
        guard case .usage? = HTTPClient.mapExecutorError(usage, isDownload: true) as? BasecampError
        else { return XCTFail("a download's non-network BasecampError is final") }
    }

    func testOnTheDefaultPathURLSessionsCannotLoadFromNetworkIsACacheMiss() async throws {
        let transport = MockTransport { _ in throw URLError(.cannotLoadFromNetwork) }
        let client = makeTestClient(transport: transport, enableRetry: true)

        do {
            _ = try await client.forAccount(accountId).projects.list(
                requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected cacheMiss")
        } catch let error as BasecampError {
            guard case .cacheMiss(_, nil) = error else { return XCTFail("expected cacheMiss, got \(error)") }
            XCTAssertFalse(error.isRetryable)
        }
        XCTAssertEqual(transport.requests.count, 1, "never retried")
    }

    func testOnTheDefaultPathAPlain504IsAnAPIError() async throws {
        let transport = MockTransport(statusCode: 504)
        let client = makeTestClient(transport: transport)
        do {
            _ = try await client.forAccount(accountId).projects.list()
            XCTFail("expected an error")
        } catch let error as BasecampError {
            guard case .api = error else { return XCTFail("expected api, got \(error)") }
        }
    }

    func testTheCachePolicySetsCacheControlOnGetsOnly() async throws {
        let transport = MockTransport(statusCode: 200, data: try projectsFixture(), headers: json)
        let account = makeTestClient(transport: transport).forAccount(accountId)

        _ = try await account.projects.list(requestOptions: RequestOptions().with(CachePolicy.Key.self, .networkOnly))
        XCTAssertEqual(transport.lastRequest?.request.value(forHTTPHeaderField: "Cache-Control"), "no-cache")

        _ = try await account.projects.list(requestOptions: RequestOptions(headers: ["Cache-Control": "max-age=0"])
            .with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertEqual(transport.lastRequest?.request.value(forHTTPHeaderField: "Cache-Control"), "max-age=0",
                       "a caller Cache-Control replaces the policy's")

        _ = try await account.projects.list()
        XCTAssertNil(transport.lastRequest?.request.value(forHTTPHeaderField: "Cache-Control"))

        let posts = MockTransport(statusCode: 503)
        _ = try? await makeTestClient(transport: posts).forAccount(accountId).comments.create(
            recordingId: 1, req: CreateCommentRequest(content: "x"),
            requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        XCTAssertNil(posts.lastRequest?.request.value(forHTTPHeaderField: "Cache-Control"))
    }

    // MARK: - Streaming bodies

    func testAStreamedUploadReachesTheExecutorAsItsBody() async throws {
        let payload = Data((0..<10_000).map { UInt8($0 % 251) })
        let executor = TestExecutor(status: 200, headers: json, body: Data(#"{"attachable_sgid":"sgid"}"#.utf8))
        let client = try makeExecutorClient(executor)

        _ = try await client.forAccount(accountId).attachments.create(
            body: .stream(contentType: "image/png", length: Int64(payload.count), open: { InputStream(data: payload) }),
            name: "a.png")

        let request = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(request.header("Content-Type"), "image/png")
        XCTAssertEqual(try request.body?.readAll(), payload)
        XCTAssertEqual(request.body?.length, Int64(payload.count))
        XCTAssertFalse(request.idempotent)
    }

    func testAStreamedUploadOnTheDefaultPathSendsItsBytesWithALength() async throws {
        let payload = Data((0..<10_000).map { UInt8($0 % 251) })
        let transport = MockTransport { request in
            (Data(#"{"attachable_sgid":"sgid"}"#.utf8), makeHTTPResponse(url: request.url!.absoluteString, statusCode: 200))
        }
        let opened = Counter()
        let client = makeTestClient(transport: transport)

        _ = try await client.forAccount(accountId).attachments.create(
            body: .stream(contentType: "image/png", length: Int64(payload.count), open: {
                opened.increment()
                return InputStream(data: payload)
            }),
            name: "a.png")

        let sent = try XCTUnwrap(transport.lastRequest?.request)
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Content-Type"), "image/png")
        XCTAssertEqual(sent.value(forHTTPHeaderField: "Content-Length"), String(payload.count))
        XCTAssertNil(sent.httpBody, "a stream is not buffered into httpBody")
        XCTAssertNotNil(sent.httpBodyStream)
        XCTAssertGreaterThanOrEqual(opened.value, 1)
    }

    // MARK: - Retry policy (read-only)

    func testTheExecutorIsHandedTheOperationsOwnRetryPolicy() async throws {
        let executor = TestExecutor(status: 503, headers: ["Retry-After": "1"])
        let account = try makeExecutorClient(executor).forAccount(accountId)

        _ = try? await account.projects.list()
        _ = try? await account.comments.create(recordingId: 7, req: CreateCommentRequest(content: "x"))
        _ = try? await account.todos.complete(todoId: 1)

        let list = try XCTUnwrap(Metadata.retryConfig(for: "ListProjects"))
        let get = executor.requests[0].retryPolicy
        XCTAssertEqual(get.maxAttempts, list.maxAttempts)
        XCTAssertEqual(get.retryOn, list.retryOn)
        XCTAssertEqual(get.baseDelayMs, list.baseDelayMs)
        XCTAssertGreaterThan(get.maxAttempts, 1)

        let create = executor.requests[1].retryPolicy
        XCTAssertEqual(create.maxAttempts, 1, "a non-idempotent POST is not retry-eligible")
        XCTAssertEqual(create.retryOn, try XCTUnwrap(Metadata.retryConfig(for: "CreateComment")).retryOn)

        let complete = executor.requests[2]
        XCTAssertEqual(complete.method, "POST")
        XCTAssertTrue(complete.idempotent, "CompleteTodo is an idempotent POST")
        XCTAssertEqual(complete.retryPolicy.maxAttempts, try XCTUnwrap(Metadata.retryConfig(for: "CompleteTodo")).maxAttempts)
        XCTAssertEqual(executor.count, 3, "the policy is information: the SDK still sends each call once")
    }

    // MARK: - An edit's read revalidates (SPEC §18 rule 7)

    func testAnEditsReadReachesTheOriginThroughAnAppCache() async throws {
        let executor = AppCachingExecutor(cached: [
            URL(string: "https://3.basecampapi.com/\(accountId)/todos/1.json")!: AppCachingExecutor.todo("stale"),
        ])
        let todos = try makeExecutorClient(executor).forAccount(accountId).todos
        let options = RequestOptions(headers: ["Cache-Control": "max-age=600", "X-Trace": "t"])
            .with(CachePolicy.Key.self, .cacheOnly)

        var contentRead: String?
        _ = try? await todos.edit(todoId: 1, requestOptions: options) { fields in
            contentRead = fields.content
            fields.content += "!"
        }
        XCTAssertEqual(contentRead, "fresh", "the closure saw the origin's copy")

        let get = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(get.method, "GET")
        XCTAssertEqual(get.header("Cache-Control"), "no-cache")
        XCTAssertEqual(get.headers.keys.filter { $0.lowercased() == "cache-control" }.count, 1)
        XCTAssertEqual(get.requestOptions[CachePolicy.Key.self], .networkOnly)
        XCTAssertEqual(get.header("X-Trace"), "t", "the caller's other headers still ride")
        XCTAssertEqual(executor.originGets, 1, "the read went to the origin, not the app cache")

        let put = try XCTUnwrap(executor.requests.last)
        XCTAssertEqual(put.method, "PUT")
        let body = try XCTUnwrap(try put.body?.readAll())
        let sent = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(sent as NSDictionary, ["content": "fresh!"] as NSDictionary, "no stale write-back")
        XCTAssertEqual(put.header("Cache-Control"), "max-age=600", "the write is unchanged")
    }

    // MARK: - Executor conformance

    func testTheDefaultExecutorPassesTheConformanceSuite() async throws {
        let report = await ExecutorConformance.run(DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance"))
        XCTAssertEqual(report.cases.map(\.name), ExecutorConformance.caseNames)
        XCTAssertTrue(report.passed, report.description)
    }


    // MARK: - write-redirect-not-followed, error-keeps-stored, redirected-read-whole

    func testAnExecutorThatFollowsAWritesRedirectFailsWriteRedirectNotFollowed() async throws {
        let report = await ExecutorConformance.run(FollowsRedirects(DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")))
        let failures = report["write-redirect-not-followed"]?.failures ?? []
        XCTAssertTrue(failures.contains { $0.hasPrefix("PUT answered 302") && $0.contains("was followed") }, report.description)
        XCTAssertTrue(failures.contains { $0.hasPrefix("POST answered 307") && $0.contains("was followed") }, report.description)
        XCTAssertTrue(failures.contains { $0.hasPrefix("client:") && $0.contains("was followed") }, report.description)
    }

    func testAnExecutorThatThrowsTheSDKsApiErrorForAWritesRedirectPassesWriteRedirectNotFollowed() async throws {
        let report = await ExecutorConformance.run(ThrowsOnWriteRedirect(DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")))
        XCTAssertEqual(report["write-redirect-not-followed"]?.passed, true, report.description)
    }

    func testTheDefaultExecutorWithItsStoreAnswersFromItThroughA5xx() async throws {
        let executor = CacheOnlyRecorder(DefaultExecutor(
            accessToken: "conformance-token", userAgent: "conformance", config: BasecampConfig(enableCache: true)))
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["error-keeps-stored"]?.passed, true, report.description)
        XCTAssertEqual(report["redirected-read-whole"]?.passed, true, report.description)
        // With a store to keep it in, the stale answer must still not be stored.
        XCTAssertEqual(report["read-your-writes"]?.passed, true, report.description)
        XCTAssertEqual(
            executor.statuses(path: Self.storedPath), [200, 200, 200],
            "the cache-only reads before and after each 5xx were answered from the store")
    }

    func testAStoringExecutorPassesFromItsStore() async throws {
        let executor = StoringExecutor(.keepsWhatTheOriginSent)
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["write-redirect-not-followed"]?.passed, true, report.description)
        XCTAssertEqual(report["error-keeps-stored"]?.passed, true, report.description)
        XCTAssertEqual(report["redirected-read-whole"]?.passed, true, report.description)
        XCTAssertEqual(executor.storeAnswers(path: Self.storedPath), 3, "the cache-only reads came from the store")
        XCTAssertEqual(executor.storeAnswers(path: ExecutorConformance.downloadPath), 2, "reads 2 and 3 were the stored 302")
    }

    func testAnExecutorThatAnswersHop1WithAnotherRedirectFailsRedirectedReadWhole() async throws {
        for (status, location) in [
            (302, "/elsewhere/download/file?sig=conformance"), (302, "/download/file"), (307, "/download/file?sig=conformance"),
        ] {
            let report = await ExecutorConformance.run(TestExecutor { request in
                request.operation.operation == "DownloadURL"
                    ? ExecutorResponse(status: status, headers: ["Location": location], body: Data())
                    : ExecutorResponse(status: 200, headers: [:], body: Data())
            })
            XCTAssertEqual(report["redirected-read-whole"]?.failures.count, 3, "\(status) \(location): \(report)")
            XCTAssertTrue(
                report["redirected-read-whole"]?.failures.allSatisfy { $0.contains("not the redirect the server sent") } ?? false,
                report.description)
        }
    }

    func testAnExecutorThatStoresA5xxFailsErrorKeepsStored() async throws {
        let report = await ExecutorConformance.run(StoringExecutor(.storesEveryStatus))
        XCTAssertEqual(report["error-keeps-stored"]?.failures, [
            "503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy",
            "500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy",
        ], report.description)
    }

    func testAnExecutorThatDropsItsEntryOnA5xxFailsErrorKeepsStored() async throws {
        let report = await ExecutorConformance.run(StoringExecutor(.dropsOnError))
        XCTAssertEqual(report["error-keeps-stored"]?.failures, [
            "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone",
            "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
        ], report.description)
    }

    // A read-retry policy like an app's (Ktor's default resends a read's 5xx
    // three times, waiting 1, 2 and 4 s) is allowed by SPEC §13 rule 2 and
    // must not change a verdict: this suite bounds no case, so the waits only
    // slow it. The double waits 100, 200 and 400 ms so the run stays short.

    func testASlowRetryingStoringExecutorPassesWhatTheBareOnePasses() async throws {
        let bare = await ExecutorConformance.run(StoringExecutor(.keepsWhatTheOriginSent))
        let inner = StoringExecutor(.keepsWhatTheOriginSent)
        let executor = SlowRetrying(inner)
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["error-keeps-stored"]?.passed, true, report.description)
        XCTAssertEqual(
            report.cases.filter { !$0.passed }.map(\.name), bare.cases.filter { !$0.passed }.map(\.name),
            "the waits change no verdict: \(report)")
        for name in ["statuses-pass-through", "non-idempotent-once"] {
            XCTAssertEqual(report[name]?.failures, bare[name]?.failures, "\(name), whose client reads of a 5xx are retried too")
        }
        XCTAssertEqual(inner.storeAnswers(path: Self.storedPath), 3, "the cache-only reads came from the store")
        XCTAssertGreaterThanOrEqual(
            executor.attempts(path: Self.storedPath, statuses: 200...599), 9,
            "the first read, then four sends for each 5xx")
        XCTAssertEqual(
            executor.attempts(path: Self.storedPath, statuses: 500...599), 8,
            "each 5xx read was resent three times")
    }

    func testASlowRetryingWrongStoringExecutorStillFailsErrorKeepsStored() async throws {
        for mode in [StoringExecutor.Mode.storesEveryStatus, .dropsOnError] {
            let bare = await ExecutorConformance.run(StoringExecutor(mode))
            let executor = SlowRetrying(StoringExecutor(mode))
            let report = await ExecutorConformance.run(executor)
            XCTAssertFalse(bare["error-keeps-stored"]?.failures.isEmpty ?? true, bare.description)
            XCTAssertEqual(report["error-keeps-stored"]?.failures, bare["error-keeps-stored"]?.failures, "\(mode): \(report)")
            XCTAssertGreaterThanOrEqual(executor.attempts(path: Self.storedPath, statuses: 500...599), 8, "\(mode) was retried")
        }
    }

    func testAnExecutorThatAnswersFromItsStoreWithAnotherBodyFailsErrorKeepsStored() async throws {
        let report = await ExecutorConformance.run(RewritesStoredBodies(StoringExecutor(.keepsWhatTheOriginSent)))
        XCTAssertEqual(report["error-keeps-stored"]?.failures, [
            "the cache-only read after the first read came back with \(Self.rewrittenStoredBody.count) bytes that are not the stored body",
            "503: the cache-only read after it came back with \(Self.rewrittenStoredBody.count) bytes that are not the stored body",
            "500: the cache-only read after it came back with \(Self.rewrittenStoredBody.count) bytes that are not the stored body",
        ], report.description)
    }

    fileprivate static let rewrittenStoredBody = Data(#"{"id":9,"name":"Stored","status":"active","created_at":"2025-01-01T00:00:00Z","updated_at":"2025-01-01T00:00:00Z","url":"https://3.basecampapi.com/1/projects/9.json","app_url":"https://3.basecamp.com/1/projects/9"}"#.utf8)

    func testAnExecutorThatKeepsARedirectAsAnEmpty200FailsRedirectedReadWhole() async throws {
        let report = await ExecutorConformance.run(StoringExecutor(.keepsRedirectsAs200))
        XCTAssertEqual(report["redirected-read-whole"]?.failures, [
            "read 2: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
            "read 3: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
        ], report.description)
    }

    private static let storedPath = "/1/projects/\(ExecutorConformance.storedProjectId).json"

    // MARK: - Revalidation (an executor resolves its own 304)

    // Over the default transport, whose session has no URLCache to answer the
    // origin's 304 with a stored 200 (URLCacheTests).
    func testTheDefaultExecutorWithItsETagCachePassesRevalidationAndFlagsTheSecondProbe() async throws {
        let executor = FlagRecorder(DefaultExecutor(
            accessToken: "conformance-token", userAgent: "conformance", config: BasecampConfig(enableCache: true)))
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["revalidation"]?.passed, true, report.description)
        XCTAssertEqual(executor.flags(path: Self.probePath), [false, true], "the second probe was its store's 304")
    }

    func testTheDefaultExecutorWithoutItsCacheNeverSetsNotModified() async throws {
        let executor = FlagRecorder(DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance"))
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["revalidation"]?.passed, true, report.description)
        XCTAssertEqual(executor.flags(path: Self.probePath), [false, false])
    }

    func testAnExecutorThatFlagsAFresh200FailsRevalidation() async throws {
        let report = await ExecutorConformance.run(FlagsEveryGet())
        XCTAssertEqual(report["revalidation"]?.passed, false, report.description)
        XCTAssertTrue(
            report["revalidation"]?.failures.contains { $0.contains("probe 1") && $0.contains("If-None-Match") } ?? false,
            report.description)
    }

    func testAnExecutorThatFlagsAStoredAnswerItNeverSentFailsRevalidation() async throws {
        let report = await ExecutorConformance.run(ETagExecutor(mode: .servesStoredAndSaysSo))
        XCTAssertEqual(report["revalidation"]?.passed, false, report.description)
        XCTAssertTrue(
            report["revalidation"]?.failures.contains { $0.contains("probe 2") && $0.contains("no request") } ?? false,
            report.description)
    }

    func testACachingExecutorThatSaysItRevalidatedPassesRevalidation() async throws {
        let executor = ETagExecutor(mode: .resolves304AndSaysSo)
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["revalidation"]?.passed, true, report.description)
        XCTAssertEqual(executor.notModifiedSeen, 2, "the second read and the second probe were real 304s")
    }

    private static let probePath = "/1/projects/\(ExecutorConformance.probeProjectId).json"

    func testAPassThroughExecutorThatSendsNoValidatorsPassesRevalidation() async throws {
        let report = await ExecutorConformance.run(ETagExecutor(mode: .noValidators))
        XCTAssertEqual(report["revalidation"]?.passed, true, report.description)
    }

    func testACachingExecutorThatResolvesItsOwn304PassesRevalidation() async throws {
        let executor = ETagExecutor(mode: .resolves304)
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["revalidation"]?.passed, true, report.description)
        XCTAssertEqual(executor.notModifiedSeen, 2, "the second read and the second probe were real 304s, resolved from the store")
    }

    func testAnExecutorThatHandsBackTheRaw304FailsRevalidation() async throws {
        let executor = ETagExecutor(mode: .returnsRaw304)
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(report["revalidation"]?.passed, false, report.description)
        XCTAssertTrue(
            report["revalidation"]?.failures.contains { $0.contains("api_error") && $0.contains("304") } ?? false,
            report.description)
        XCTAssertEqual(executor.notModifiedSeen, 2, "the second read's and the second probe's")
    }

    // MARK: - notModified (SPEC §13 "Revalidated responses")

    func testOnRequestEndReportsAFlaggedGetAnswered2xxAsFromCache() async throws {
        let hooks = HookLog()
        let body = try projectsFixture()
        let executor = TestExecutor { _ in ExecutorResponse(status: 200, headers: json, body: body, notModified: true) }
        let client = try makeExecutorClient(executor, hooks: hooks)

        _ = try await client.forAccount(accountId).projects.list()

        XCTAssertEqual(hooks.fromCache, [true])
    }

    func testOnRequestEndIgnoresTheFlagOffAGet() async throws {
        let hooks = HookLog()
        let executor = TestExecutor { _ in ExecutorResponse(status: 204, notModified: true) }
        let client = try makeExecutorClient(executor, hooks: hooks)

        try await client.forAccount(accountId).todos.complete(todoId: 1)

        XCTAssertEqual(executor.requests.first?.method, "POST")
        XCTAssertEqual(hooks.fromCache, [false])
    }

    func testAFlagged304IsStillAnAPIErrorAndNotFromCache() async throws {
        let hooks = HookLog()
        let executor = TestExecutor { _ in ExecutorResponse(status: 304, notModified: true) }
        let client = try makeExecutorClient(executor, hooks: hooks)

        do {
            _ = try await client.forAccount(accountId).projects.list()
            XCTFail("expected api_error")
        } catch let error as BasecampError {
            XCTAssertEqual(conformanceCode(error), "api_error")
            XCTAssertEqual(error.httpStatusCode, 304)
        }
        XCTAssertEqual(hooks.fromCache, [false])
    }

    func testAnUnflaggedGetIsNotFromCache() async throws {
        let hooks = HookLog()
        let executor = TestExecutor(status: 200, headers: json, body: try projectsFixture())
        let client = try makeExecutorClient(executor, hooks: hooks)

        _ = try await client.forAccount(accountId).projects.list()

        XCTAssertEqual(hooks.fromCache, [false])
    }

    func testAnExecutorThatRetriesMutationsFailsTheSuite() async throws {
        let report = await ExecutorConformance.run(RetryingEverything(DefaultExecutor(
            accessToken: "conformance-token", userAgent: "conformance",
            config: BasecampConfig(enableRetry: false))))
        XCTAssertFalse(report.passed)
        XCTAssertEqual(report["non-idempotent-once"]?.passed, false, report.description)
        XCTAssertEqual(report["sends-as-given"]?.passed, true, report.description)
    }

    func testAnExecutorThatAppendsASecondUserAgentFailsTheSuite() async throws {
        let report = await ExecutorConformance.run(AppendingUserAgent())
        XCTAssertEqual(report["sends-as-given"]?.passed, false, report.description)
        XCTAssertTrue(
            report["sends-as-given"]?.failures.contains { $0.contains("User-Agent") } ?? false, report.description)
        XCTAssertEqual(Self.failingBesidesURLCache(report), ["sends-as-given"], report.description)
    }

    /// The failing cases, less what these fixtures' shared `URLSession`
    /// (`.default`, so `URLCache.shared`) fails for reasons of its own:
    /// fresh-after-store's step 6 can see it revalidate with the ETag of the
    /// copy it held before step 4's 200 (observed with Xcode 27.3). Whether
    /// that is URLCache's asynchronous write or its policy is not settled
    /// here, so only that one failure is set aside, and only when it is the
    /// case's sole failure.
    static func failingBesidesURLCache(_ report: ExecutorConformanceReport) -> [String] {
        report.cases.filter { result in
            guard !result.passed else { return false }
            return !(result.name == "fresh-after-store" && result.failures.count == 1
                && result.failures[0].hasPrefix("step 6: a GET carrying Fresh-After and no-cache reached the server with If-None-Match"))
        }.map(\.name)
    }

    func testAnExecutorThatReplacesTheUserAgentWithTheAppsOwnPassesTheSuite() async throws {
        let executor = ReplacingUserAgent()
        let report = await ExecutorConformance.run(executor)
        XCTAssertEqual(Self.failingBesidesURLCache(report), [], report.description)
        XCTAssertFalse(executor.supportsUploadProgress, "progress is undeclared, so streaming-body checks only the bytes")
        XCTAssertEqual(report["streaming-body"]?.passed, true, report.description)
    }

    func testAnExecutorThatDeclaresProgressButNeverReportsItFailsStreamingBody() async throws {
        let report = await ExecutorConformance.run(ReplacingUserAgent(claimsProgress: true))
        XCTAssertEqual(report["streaming-body"]?.passed, false, report.description)
    }

    func testUploadProgressIsADeclaredCapability() async throws {
        XCTAssertFalse(try makeExecutorClient(TestExecutor(status: 200)).supportsUploadProgress)
        XCTAssertTrue(try makeExecutorClient(ReplacingUserAgent(claimsProgress: true)).supportsUploadProgress)
        XCTAssertTrue(BasecampClient(accessToken: "t", userAgent: "u").supportsUploadProgress, "URLSessionTransport reports")
        XCTAssertTrue(DefaultExecutor(accessToken: "t", userAgent: "u").supportsUploadProgress)
        XCTAssertFalse(DefaultExecutor(accessToken: "t", userAgent: "u", transport: MockTransport { _ in throw URLError(.badURL) }).supportsUploadProgress)
        XCTAssertFalse(makeTestClient(transport: MockTransport { _ in throw URLError(.badURL) }).supportsUploadProgress)
    }

    // MARK: - The cache policy is a GET's

    func testACacheOnlyEditSendsItsWriteWithTheDefaultPolicy() async throws {
        let executor = AppCachingExecutor(cached: [:])
        let todos = try makeExecutorClient(executor).forAccount(accountId).todos
        let options = RequestOptions().with(CachePolicy.Key.self, .cacheOnly)

        _ = try await todos.edit(todoId: 1, requestOptions: options) { $0.dueOn = "2026-12-31" }

        XCTAssertEqual(executor.requests.map(\.method), ["GET", "PUT"])
        XCTAssertEqual(executor.requests[0].requestOptions[CachePolicy.Key.self], .networkOnly, "rule 7's read")
        XCTAssertEqual(executor.requests[1].requestOptions[CachePolicy.Key.self], .default, "the write is not a cache read")
        XCTAssertNil(executor.requests[1].header("Cache-Control"))
    }

    func testANonGetUnderTheDefaultStackCarriesNoPolicyHeaderOrPolicy() async throws {
        let transport = MockTransport { request in
            (Data(), makeHTTPResponse(url: request.url!.absoluteString, statusCode: 204))
        }
        let todos = makeTestClient(transport: transport).forAccount(accountId).todos

        try await todos.complete(todoId: 1, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))

        let sent = try XCTUnwrap(transport.requests.first)
        XCTAssertNil(sent.request.value(forHTTPHeaderField: "Cache-Control"))
        XCTAssertEqual(sent.requestOptions?[CachePolicy.Key.self], .default)
    }

    func testAnExecutorThatNeverSendsCannotPassCancellation() async throws {
        let report = await ExecutorConformance.run(WaitsForCancellationLocally())
        XCTAssertEqual(report["cancellation"]?.passed, false, report.description)
        XCTAssertTrue(
            report["cancellation"]?.failures.contains { $0.contains("never reached the server") } ?? false,
            report.description)
    }

    func testTheCancellationHoldOutlastsTheBound() {
        // An executor that ignores cancellation is only caught if the server
        // is still holding when the bound expires.
        XCTAssertGreaterThanOrEqual(ExecutorConformance.holdSeconds, 10 * ExecutorConformance.cancellationBound)
    }

    func testDefaultExecutorReportsTheTypedOutcomes() async throws {
        let request = ExecutorRequest(
            operation: OperationInfo(service: "Todos", operation: "GetTodo", resourceType: "todo", isMutation: false),
            method: "GET", url: URL(string: "https://3.basecampapi.com/999999999/todos/42.json")!,
            headers: ["User-Agent": "test-suite", "Accept": "application/json"], idempotent: true,
            requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
        let missing = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false, enableCache: true),
            transport: MockTransport(statusCode: 200))
        do {
            _ = try await missing.execute(request)
            XCTFail("nothing stored")
        } catch {
            XCTAssertEqual(error as? ExecutorError, .cacheMiss, "got \(error)")
        }

        let slow = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false),
            transport: MockTransport { _ in throw URLError(.timedOut) })
        let plain = ExecutorRequest(
            operation: request.operation, method: "GET", url: request.url,
            headers: request.headers, idempotent: true)
        do {
            _ = try await slow.execute(plain)
            XCTFail("timed out")
        } catch {
            XCTAssertEqual(error as? ExecutorError, .timedOut, "got \(error)")
        }
    }

    // MARK: - Download hop 1 retries by its own set (SPEC §14) through a wrapper

    private static let downloadSource = "https://3.basecampapi.com/999999999/blobs/abc/download/report.txt"

    private static func wrappedDefaultExecutorClient(
        _ hop1: MockTransport, storage: MockTransport
    ) throws -> BasecampClient {
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: hop1)
        return try makeExecutorClient(Forwards(inner: inner), signedDownloadTransport: storage)
    }

    func testAWrappedDefaultExecutorDoesNotRetryAHop1500() async throws {
        let hop1 = MockTransport { request in
            (Data("{}".utf8), makeHTTPResponse(url: request.url!.absoluteString, statusCode: 500))
        }
        let storage = MockTransport(statusCode: 200, data: Data("file".utf8))
        let client = try Self.wrappedDefaultExecutorClient(hop1, storage: storage)
        do {
            _ = try await client.forAccount("999999999").downloadURL(Self.downloadSource)
            XCTFail("a 500 on hop 1 is an error")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 500, "got \(error)")
        }
        XCTAssertEqual(hop1.requests.count, 1, "500 is outside the download set: sent once")
        XCTAssertEqual(storage.requests.count, 0)
    }

    func testAWrappedDefaultExecutorRetriesAHop1503ThenFollowsTheRedirect() async throws {
        let signed = "https://storage.example.com/blob?sig=secret-signature"
        let sends = Counter()
        let hop1 = MockTransport { request in
            let url = request.url!.absoluteString
            sends.increment()
            return sends.value == 1
                ? (Data(), makeHTTPResponse(url: url, statusCode: 503, headers: ["Retry-After": "0"]))
                : (Data(), makeHTTPResponse(url: url, statusCode: 302, headers: ["Location": signed]))
        }
        let storage = MockTransport(statusCode: 200, data: Data("file".utf8), headers: ["Content-Type": "text/plain"])
        let client = try Self.wrappedDefaultExecutorClient(hop1, storage: storage)

        let result = try await client.forAccount("999999999").downloadURL(Self.downloadSource)

        XCTAssertEqual(result.body, Data("file".utf8))
        XCTAssertEqual(hop1.requests.count, 2, "503 is in the download set: retried once")
        XCTAssertEqual(storage.requests.map { $0.request.url?.absoluteString }, [signed], "then hop 2 is fetched")
    }

    func testAnAppExecutorSeesTheDownloadRetrySetOnHop1() async throws {
        let executor = TestExecutor { _ in ExecutorResponse(status: 200, body: Data("file".utf8)) }
        _ = try await makeExecutorClient(executor).forAccount("999999999").downloadURL(Self.downloadSource)
        let hop1 = try XCTUnwrap(executor.requests.first)
        XCTAssertEqual(hop1.retryPolicy.retryOn, [429, 502, 503, 504])
        XCTAssertEqual(hop1.retryPolicy.maxAttempts, 3)
    }

    // MARK: - The default executor honours the whole retryPolicy it is handed

    private static func flaky503() -> MockTransport {
        MockTransport { request in
            (Data("{}".utf8), makeHTTPResponse(
                url: request.url!.absoluteString, statusCode: 503, headers: ["Retry-After": "0"]))
        }
    }

    private static func wrapped(_ transport: MockTransport, _ narrow: @escaping @Sendable (inout RetryConfig) -> Void) throws -> BasecampClient {
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: transport)
        return try makeExecutorClient(NarrowsRetry(inner: inner, narrow: narrow))
    }

    func testAWrapperThatCapsMaxAttemptsToOneSendsA503dGetOnce() async throws {
        let transport = Self.flaky503()
        let client = try Self.wrapped(transport) {
            $0 = RetryConfig(maxAttempts: 1, baseDelayMs: $0.baseDelayMs, backoff: $0.backoff, retryOn: $0.retryOn)
        }
        _ = try? await client.forAccount("999999999").todos.get(todoId: 42)
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testAWrapperThatNarrowsRetryOnTo429SendsA503dGetOnce() async throws {
        let transport = Self.flaky503()
        let client = try Self.wrapped(transport) {
            $0 = RetryConfig(maxAttempts: $0.maxAttempts, baseDelayMs: $0.baseDelayMs, backoff: $0.backoff, retryOn: [429])
        }
        _ = try? await client.forAccount("999999999").todos.get(todoId: 42)
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testAWrapperThatNarrowsADownloadsRetryOnSendsA503dHop1Once() async throws {
        let transport = Self.flaky503()
        let client = try Self.wrapped(transport) {
            $0 = RetryConfig(maxAttempts: $0.maxAttempts, baseDelayMs: $0.baseDelayMs, backoff: $0.backoff, retryOn: [429])
        }
        _ = try? await client.forAccount("999999999").downloadURL(Self.downloadSource)
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testAnUnwrappedGetAnswering503StillRetries() async throws {
        let transport = Self.flaky503()
        _ = try? await makeTestClient(transport: transport, enableRetry: true).forAccount("999999999").todos.get(todoId: 42)
        XCTAssertEqual(transport.requests.count, RetryConfig.default.maxAttempts)
    }

    func testAnAppExecutorOnAClientWithoutRetrySeesOneAttempt() async throws {
        let executor = TestExecutor { _ in ExecutorResponse(status: 200, body: try JSONSerialization.data(withJSONObject: fullTodoJSON(id: 42))) }
        _ = try await makeExecutorClient(executor, enableRetry: false).forAccount("999999999").todos.get(todoId: 42)
        XCTAssertEqual(executor.requests.first?.retryPolicy.maxAttempts, 1, "the client's retry cap applies to the policy it hands over")
        XCTAssertEqual(executor.requests.first?.retryPolicy.retryOn, RetryConfig.default.retryOn)
    }

    func testDefaultExecutorKeepsThe504OfACacheMiss() async throws {
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false),
            transport: MockTransport(statusCode: 504))
        let todos = try makeExecutorClient(inner, enableRetry: false).forAccount("999999999").todos
        do {
            _ = try await todos.get(todoId: 42, requestOptions: RequestOptions().with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("expected cacheMiss")
        } catch let error as BasecampError {
            guard case .cacheMiss(_, let status) = error else { return XCTFail("expected cacheMiss, got \(error)") }
            XCTAssertEqual(status, 504, "the origin's 504 survives the default executor")
        }
    }

    func testDefaultExecutorSendsTheHeadersAWrappingExecutorPassedOn() async throws {
        let transport = MockTransport { request in
            (Data("[]".utf8), makeHTTPResponse(url: request.url!.absoluteString))
        }
        let inner = DefaultExecutor(
            accessToken: "t", userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false), transport: transport)
        let client = try makeExecutorClient(RewritesTrace(inner: inner))

        _ = try await client.forAccount(accountId).projects.list(requestOptions: RequestOptions(headers: ["X-Trace": "caller"]))

        XCTAssertEqual(transport.requests.first?.request.value(forHTTPHeaderField: "X-Trace"), "wrapper")
    }

    func testAnExecutorThatThrowsBasecampsCacheMissFailsCacheMiss() async throws {
        let report = await ExecutorConformance.run(ThrowsBasecampCacheMiss())
        XCTAssertEqual(report["cache-miss"]?.passed, false, report.description)
    }

    func testAnExecutorThatIgnoresCancellationFailsCancellationWithoutHanging() async throws {
        let started = Date()
        let report = await ExecutorConformance.run(IgnoresCancellation())
        XCTAssertEqual(report["cancellation"]?.passed, false, report.description)
        XCTAssertTrue(
            report["cancellation"]?.failures.contains { $0.contains("did not end") } ?? false, report.description)
        XCTAssertLessThan(Date().timeIntervalSince(started), 25, "the case is bounded")
    }

    func testAnExecutorThatSendsACacheOnlyReadTwiceFailsCacheMiss() async throws {
        let report = await ExecutorConformance.run(SendsCacheOnlyTwice())
        XCTAssertEqual(report["cache-miss"]?.passed, false, report.description)
        XCTAssertTrue(
            report["cache-miss"]?.failures.contains { $0.contains("reached the server") } ?? false, report.description)
    }

    func testAnExecutorThatDropsHeadersAndMasksStatusesFailsTheSuite() async throws {
        let report = await ExecutorConformance.run(Sloppy(DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")))
        XCTAssertFalse(report.passed)
        XCTAssertEqual(report["sends-as-given"]?.passed, false, report.description)
        XCTAssertEqual(report["statuses-pass-through"]?.passed, false, report.description)
        XCTAssertEqual(report["cancellation"]?.passed, false, report.description)
    }

    /// An executor that keeps the cache-only promise in its result but not on
    /// the wire: it drops Cache-Control and the cache policy, goes to the
    /// origin, discards the answer and reports a miss. Only the directive
    /// check catches it.
    func testAnExecutorThatStripsOnlyIfCachedFailsCacheMissOnTheWire() async throws {
        let report = await ExecutorConformance.run(StripsOnlyIfCached())
        XCTAssertEqual(report["cache-miss"]?.failures, [
            "/cache/never-fetched reached the server without only-if-cached",
            "client: /200/projects.json reached the server without only-if-cached",
        ], report.description)
        XCTAssertEqual(report.cases.filter { !$0.passed }.map(\.name), ["cache-miss"], report.description)
    }

    /// An executor that answers cancellation at once but leaves its send
    /// running, detached from the caller, fails cancellation on the open
    /// exchange, both halves, and only that.
    func testAnExecutorThatLeavesACancelledSendRunningFailsCancellation() async throws {
        let detaching = DetachesItsSend()
        let report = await ExecutorConformance.run(detaching)
        // The suite released its holds and stopped its server: every detached
        // send has ended, so none outlives the test.
        await detaching.drain()
        XCTAssertEqual(report["cancellation"]?.failures, [
            "cancelling the execute left the request open at the server",
            "client: cancelling the call left the request open at the server",
        ], report.description)
        XCTAssertEqual(report.cases.filter { !$0.passed }.map(\.name), ["cancellation"], report.description)
    }

    /// An executor that hedges the held GET, sending it twice at once, and on
    /// cancellation cancels only the send it awaits, leaving the other running
    /// detached, fails cancellation: one exchange closing is not enough.
    func testAnExecutorThatCancelsOnlyOneOfTwoHeldSendsFailsCancellation() async throws {
        let hedging = HedgesHeldReads()
        let report = await ExecutorConformance.run(hedging)
        await hedging.drain()
        XCTAssertEqual(report["cancellation"]?.failures, [
            "cancelling the execute left the request open at the server",
            "client: cancelling the call left the request open at the server",
        ], report.description)
        XCTAssertEqual(report.cases.filter { !$0.passed }.map(\.name), ["cancellation"], report.description)
    }

    /// An executor that sends a streamed body twice, reopening it, and answers
    /// with the first response fails streaming-body on the send count alone.
    func testAnExecutorThatSendsAStreamTwiceFailsStreamingBody() async throws {
        let report = await ExecutorConformance.run(SendsStreamsTwice())
        XCTAssertEqual(report["streaming-body"]?.failures, ["the body was sent 2 times, not once"], report.description)
        XCTAssertEqual(report.cases.filter { !$0.passed }.map(\.name), ["streaming-body"], report.description)
    }
}

/// Sends a cache-only read as an ordinary one (no Cache-Control, no cache
/// policy), throws the origin's answer away and reports a miss.
private struct StripsOnlyIfCached: RequestExecutor {
    let inner = DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        guard request.header("Cache-Control")?.contains("only-if-cached") == true
                || request.requestOptions[CachePolicy.Key.self] == .cacheOnly else {
            return try await inner.execute(request)
        }
        let stripped = request.headers.filter { $0.key.caseInsensitiveCompare("Cache-Control") != .orderedSame }
        _ = try await inner.execute(ExecutorRequest(
            operation: request.operation, method: request.method, url: request.url,
            headers: stripped, body: request.body, idempotent: request.idempotent,
            requestOptions: RequestOptions(), retryPolicy: request.retryPolicy))
        throw ExecutorError.cacheMiss
    }
}

/// Sends a streamed body twice, reopening it, and answers with the first
/// response.
private struct SendsStreamsTwice: RequestExecutor {
    let inner = DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")
    var supportsUploadProgress: Bool { inner.supportsUploadProgress }
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        guard request.body != nil, request.url.path == "/upload" else { return try await inner.execute(request) }
        let first = try await inner.execute(request)
        _ = try? await inner.execute(request)
        return first
    }
}

/// Sends each held GET twice through the default executor, both started
/// together: a hedge in a detached task the caller's cancellation never
/// reaches, and the send it awaits, which that cancellation ends 500 ms late.
/// The lag lets both sends reach the server before the first closes, so the
/// suite always sees two arrivals and one close, not a close that beat the
/// hedge's arrival; execute still ends as cancellation well inside the case's
/// bound.
private final class HedgesHeldReads: RequestExecutor, @unchecked Sendable {
    let inner = DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")
    private let lock = NSLock()
    private var hedges: [Task<Void, Never>] = []

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        guard ["/hold", "/7777/projects.json"].contains(request.url.path) else {
            return try await inner.execute(request)
        }
        let inner = self.inner
        let hedge = Task.detached { _ = try? await inner.execute(request) }
        lock.withLock { hedges.append(hedge) }
        let send = Task { try await inner.execute(request) }
        return try await withTaskCancellationHandler {
            try await send.value
        } onCancel: {
            Task {
                try? await Task.sleep(nanoseconds: 500_000_000)
                send.cancel()
            }
        }
    }

    func drain() async {
        for hedge in lock.withLock({ hedges }) { await hedge.value }
    }
}

/// Sends through the default executor in a detached task the caller's
/// cancellation never reaches, and throws CancellationError as soon as the
/// caller is cancelled.
private final class DetachesItsSend: RequestExecutor, @unchecked Sendable {
    let inner = DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")
    private let lock = NSLock()
    private var sends: [Task<Void, Never>] = []

    /// Resumes the caller once: with the send's result, or with cancellation.
    final class Outcome: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<ExecutorResponse, any Error>?
        private var early: Result<ExecutorResponse, any Error>?

        func wait(_ continuation: CheckedContinuation<ExecutorResponse, any Error>) {
            let settled = lock.withLock { () -> Result<ExecutorResponse, any Error>? in
                if let early { return early }
                self.continuation = continuation
                return nil
            }
            if let settled { continuation.resume(with: settled) }
        }

        func settle(_ result: Result<ExecutorResponse, any Error>) {
            let waiting = lock.withLock { () -> CheckedContinuation<ExecutorResponse, any Error>? in
                if early != nil { return nil }
                early = result
                defer { continuation = nil }
                return continuation
            }
            waiting?.resume(with: result)
        }
    }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let inner = self.inner
        let outcome = Outcome()
        let send = Task.detached {
            let result: Result<ExecutorResponse, any Error>
            do { result = .success(try await inner.execute(request)) } catch { result = .failure(error) }
            outcome.settle(result)
        }
        lock.withLock { sends.append(send) }
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { outcome.wait($0) }
        } onCancel: {
            outcome.settle(.failure(CancellationError()))
        }
    }

    func drain() async {
        for send in lock.withLock({ sends }) { await send.value }
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var _value = 0
    var value: Int { lock.withLock { _value } }
    func increment() { lock.withLock { _value += 1 } }
}

/// An app executor with its own response cache: a GET is answered from it
/// unless the request says Cache-Control: no-cache. The origin has a fresher
/// to-do than the cache does.
private final class AppCachingExecutor: RequestExecutor, @unchecked Sendable {
    private let lock = NSLock()
    private var cache: [URL: Data]
    private var _requests: [ExecutorRequest] = []
    private var _originGets = 0

    init(cached: [URL: Data]) { cache = cached }

    static func todo(_ content: String) -> Data {
        var json = fullTodoJSON(id: 1)
        json["content"] = content
        return try! JSONSerialization.data(withJSONObject: json)
    }

    var requests: [ExecutorRequest] { lock.withLock { _requests } }
    var originGets: Int { lock.withLock { _originGets } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        lock.withLock { _requests.append(request) }
        let json = ["Content-Type": "application/json"]
        if request.method == "GET" {
            if request.header("Cache-Control") != "no-cache", let hit = lock.withLock({ cache[request.url] }) {
                return ExecutorResponse(status: 200, headers: json, body: hit)
            }
            lock.withLock { _originGets += 1 }
            return ExecutorResponse(status: 200, headers: json, body: Self.todo("fresh"))
        }
        return ExecutorResponse(status: 200, headers: json, body: Self.todo("written"))
    }
}

/// Sets every header as given, but replaces the SDK's User-Agent with the
/// app's own, keeping the SDK's token after it, as SPEC §13 recommends.
/// Sends the body as bytes and never reports progress.
private struct ReplacingUserAgent: RequestExecutor {
    var claimsProgress = false
    var supportsUploadProgress: Bool { claimsProgress }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        urlRequest.setValue("BC3 iOS/5.0 \(request.header("User-Agent") ?? "")", forHTTPHeaderField: "User-Agent")
        // URLCache answers a GET from an entry still fresh by max-age; a read
        // carrying Fresh-After must reach the server, so it asks to revalidate.
        if request.header("Fresh-After") != nil { urlRequest.setValue("no-cache", forHTTPHeaderField: "Cache-Control") }
        if let body = request.body { urlRequest.httpBody = try body.readAll() }
        let data: Data, response: URLResponse
        do {
            (data, response) = try await appSession.data(for: urlRequest)
        } catch let error as URLError where error.code == .cannotLoadFromNetwork {
            throw ExecutorError.cacheMiss  // URLSession's answer to only-if-cached with nothing stored
        }
        let http = response as! HTTPURLResponse
        var headers: [String: String] = [:]
        for (name, value) in http.allHeaderFields { headers[String(describing: name)] = String(describing: value) }
        return ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
    }
}

/// The session an app executor in these tests sends on: URLSession's
/// defaults, except that a write's redirect is returned, not followed (SPEC
/// §13 "Request Executor" rule 4), as the README tells an app to do.
private let appSession = URLSession(configuration: .default, delegate: RefusesWriteRedirects(), delegateQueue: nil)

private final class RefusesWriteRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        let method = task.originalRequest?.httpMethod?.uppercased() ?? "GET"
        completionHandler(method == "GET" || method == "HEAD" ? request : nil)
    }
}

/// Sends through URLSession the way an interceptor that appends its own
/// User-Agent does: the header arrives twice over (comma-joined).
private struct AppendingUserAgent: RequestExecutor {
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        urlRequest.addValue("AppInterceptor/1.0", forHTTPHeaderField: "User-Agent")
        // URLCache answers a GET from an entry still fresh by max-age; a read
        // carrying Fresh-After must reach the server, so it asks to revalidate.
        if request.header("Fresh-After") != nil { urlRequest.setValue("no-cache", forHTTPHeaderField: "Cache-Control") }
        if let body = request.body { urlRequest.httpBody = try body.readAll() }
        let data: Data, response: URLResponse
        do {
            (data, response) = try await appSession.data(for: urlRequest)
        } catch let error as URLError where error.code == .cannotLoadFromNetwork {
            throw ExecutorError.cacheMiss  // URLSession's answer to only-if-cached with nothing stored
        }
        let http = response as! HTTPURLResponse
        var headers: [String: String] = [:]
        for (name, value) in http.allHeaderFields { headers[String(describing: name)] = String(describing: value) }
        return ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
    }
}

/// A plain executor over an uncached session that may send validators:
/// `.noValidators` never does; `.resolves304` adds If-None-Match from its
/// store and answers a 304 with the stored 200, and `.resolves304AndSaysSo`
/// sets notModified on it as well; `.returnsRaw304` adds it and hands the
/// 304 back, which a client maps to api_error; `.servesStoredAndSaysSo`
/// answers a stored GET without sending it and sets notModified anyway.
private final class ETagExecutor: RequestExecutor, @unchecked Sendable {
    enum Mode { case noValidators, resolves304, resolves304AndSaysSo, returnsRaw304, servesStoredAndSaysSo }
    let mode: Mode
    private let session: URLSession
    private let lock = NSLock()
    private var stored: [URL: (etag: String, response: ExecutorResponse)] = [:]
    private var notModified = 0

    init(mode: Mode) {
        self.mode = mode
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    var notModifiedSeen: Int { lock.withLock { notModified } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        let entry = lock.withLock { stored[request.url] }
        if mode == .servesStoredAndSaysSo, request.method == "GET", let entry {
            return Self.saysNotModified(entry.response)
        }
        if mode != .noValidators, request.method == "GET", let entry {
            urlRequest.setValue(entry.etag, forHTTPHeaderField: "If-None-Match")
        }
        if let body = request.body { urlRequest.httpBody = try body.readAll() }
        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch let error as URLError where error.code == .cannotLoadFromNetwork {
            throw ExecutorError.cacheMiss
        }
        let http = response as! HTTPURLResponse
        var headers: [String: String] = [:]
        for (name, value) in http.allHeaderFields { headers[String(describing: name)] = String(describing: value) }
        let result = ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
        if http.statusCode == 304, urlRequest.value(forHTTPHeaderField: "If-None-Match") != nil {
            // Counted for the revalidation case's reads; fresh-after-store's
            // own 304s are that case's business.
            if !request.url.path.hasPrefix("/fresh-after-store/") { lock.withLock { notModified += 1 } }
            if mode == .resolves304, let entry { return entry.response }
            if mode == .resolves304AndSaysSo, let entry { return Self.saysNotModified(entry.response) }
            return result
        }
        if request.method == "GET", http.statusCode == 200, let etag = http.value(forHTTPHeaderField: "ETag") {
            lock.withLock { stored[request.url] = (etag, result) }
        }
        return result
    }

    private static func saysNotModified(_ response: ExecutorResponse) -> ExecutorResponse {
        ExecutorResponse(
            status: response.status, headers: response.headers, body: response.body, url: response.url,
            notModified: true)
    }
}

/// Forwards to `inner` and keeps each response's notModified, by path.
private final class FlagRecorder: RequestExecutor, @unchecked Sendable {
    let inner: any RequestExecutor
    private let lock = NSLock()
    private var recorded: [(path: String, notModified: Bool)] = []

    init(_ inner: any RequestExecutor) { self.inner = inner }

    func flags(path: String) -> [Bool] {
        lock.withLock { recorded.filter { $0.path == path }.map(\.notModified) }
    }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        lock.withLock { recorded.append((request.url.path, response.notModified)) }
        return response
    }
}

/// Says every GET's 200 was revalidated, though nothing sent a validator.
private struct FlagsEveryGet: RequestExecutor {
    let inner = DefaultExecutor(accessToken: "conformance-token", userAgent: "conformance")

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        return ExecutorResponse(
            status: response.status, headers: response.headers, body: response.body, url: response.url,
            notModified: request.method == "GET" && response.status == 200)
    }
}

/// Sends a request over URLSession as given.
private func sendOverURLSession(_ request: ExecutorRequest) async throws -> ExecutorResponse {
    var urlRequest = URLRequest(url: request.url, timeoutInterval: 20)
    urlRequest.httpMethod = request.method
    for (name, value) in request.headers where name.caseInsensitiveCompare("Cache-Control") != .orderedSame {
        urlRequest.setValue(value, forHTTPHeaderField: name)
    }
    urlRequest.httpBody = try request.body?.readAll()
    let session = URLSession(configuration: .ephemeral)
    let (data, response) = try await session.data(for: urlRequest)
    let http = response as! HTTPURLResponse
    var headers: [String: String] = [:]
    for (name, value) in http.allHeaderFields { headers[String(describing: name)] = String(describing: value) }
    return ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
}

/// Sends every request, but in a detached task, so cancelling the caller
/// never reaches it: the request runs on to its own timeout.
private struct IgnoresCancellation: RequestExecutor {
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        try await Task.detached { try await sendOverURLSession(request) }.value
    }
}

/// Rewrites the caller's X-Trace before handing the request to the default executor.
private struct RewritesTrace: RequestExecutor {
    let inner: DefaultExecutor
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var headers = request.headers
        headers["X-Trace"] = "wrapper"
        return try await inner.execute(ExecutorRequest(
            operation: request.operation, method: request.method, url: request.url, headers: headers,
            body: request.body, idempotent: request.idempotent, requestOptions: request.requestOptions))
    }
}

/// Misses a cache-only read with the SDK's error rather than the typed one.
private struct ThrowsBasecampCacheMiss: RequestExecutor {
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        guard request.requestOptions[CachePolicy.Key.self] == .cacheOnly else { return try await sendOverURLSession(request) }
        throw BasecampError.cacheMiss(message: "miss", httpStatus: nil)
    }
}

/// Sends a cache-only read to the origin twice before calling it a miss.
private struct SendsCacheOnlyTwice: RequestExecutor {
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        guard request.requestOptions[CachePolicy.Key.self] == .cacheOnly else { return try await sendOverURLSession(request) }
        _ = try? await sendOverURLSession(request)
        _ = try? await sendOverURLSession(request)
        throw ExecutorError.cacheMiss
    }
}

/// Sends nothing: waits locally until cancelled, then throws cancellation.
private struct WaitsForCancellationLocally: RequestExecutor {
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        // Only the cancellation case's requests wait; every other case gets a
        // bare 200 at once, so the suite fails those fast.
        let path = request.url.path
        if path == "/hold" {
            try await Task.sleep(nanoseconds: 30_000_000_000)
        }
        return ExecutorResponse(status: 200)
    }
}

/// Retries every 5xx, mutations included: what the suite exists to catch.
private struct RetryingEverything: RequestExecutor {
    let inner: any RequestExecutor
    init(_ inner: any RequestExecutor) { self.inner = inner }
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var response = try await inner.execute(request)
        var attempts = 1
        while response.status >= 500, attempts < 3 {
            attempts += 1
            response = try await inner.execute(request)
        }
        return response
    }
}

/// Drops caller headers, turns errors into 200s, ignores cancellation.
private struct Sloppy: RequestExecutor {
    let inner: any RequestExecutor
    init(_ inner: any RequestExecutor) { self.inner = inner }
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let stripped = ExecutorRequest(
            operation: request.operation, method: request.method, url: request.url,
            headers: request.headers.filter { $0.key == "User-Agent" }, body: request.body,
            idempotent: request.idempotent, requestOptions: request.requestOptions)
        let response = try await Task.detached { try await inner.execute(stripped) }.value
        return response.status >= 300
            ? ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: Data("[]".utf8))
            : response
    }
}

/// Hands every request to the executor it wraps, unchanged.
private struct Forwards: RequestExecutor {
    let inner: any RequestExecutor
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse { try await inner.execute(request) }
}

/// Narrows the retry policy it is handed, then delegates.
private struct NarrowsRetry: RequestExecutor {
    let inner: any RequestExecutor
    let narrow: @Sendable (inout RetryConfig) -> Void
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var narrowed = request
        narrow(&narrowed.retryPolicy)
        return try await inner.execute(narrowed)
    }
}


/// Follows every redirect its inner executor returns, writes included, with
/// the same method, headers and body: what a URLSession delegate that hands
/// back every hop (bc3-ios's `SameOriginRedirectDelegate`) does to a PUT.
private struct FollowsRedirects: RequestExecutor {
    let inner: any RequestExecutor
    init(_ inner: any RequestExecutor) { self.inner = inner }
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var current = request
        var response = try await inner.execute(current)
        var hops = 0
        while (300...399).contains(response.status), hops < 5,
              let location = response.headers.first(where: { $0.key.lowercased() == "location" })?.value,
              let next = URL(string: location, relativeTo: current.url)?.absoluteURL {
            hops += 1
            current = ExecutorRequest(
                operation: current.operation, method: current.method, url: next, headers: current.headers,
                body: current.body, idempotent: current.idempotent, requestOptions: current.requestOptions)
            response = try await inner.execute(current)
        }
        return response
    }
}

/// Throws the SDK's own api_error, carrying the status, for a 3xx answering
/// a write, as TypeScript's default executor rejects one.
private struct ThrowsOnWriteRedirect: RequestExecutor {
    let inner: any RequestExecutor
    init(_ inner: any RequestExecutor) { self.inner = inner }
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        if (300...399).contains(response.status), request.method != "GET", request.method != "HEAD" {
            throw BasecampError.api(
                message: "redirect not followed", httpStatus: response.status, hint: nil, requestId: nil,
                decodeFailure: nil, retryAfterSeconds: nil)
        }
        return response
    }
}

/// Records the status of every cacheOnly GET its inner executor answers.
private final class CacheOnlyRecorder: RequestExecutor, @unchecked Sendable {
    let inner: any RequestExecutor
    private let lock = NSLock()
    private var seen: [(String, Int)] = []
    init(_ inner: any RequestExecutor) { self.inner = inner }

    func statuses(path: String) -> [Int] { lock.withLock { seen.filter { $0.0 == path }.map(\.1) } }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        if request.requestOptions[CachePolicy.Key.self] == .cacheOnly {
            lock.withLock { seen.append((request.url.path, response.status)) }
        }
        return response
    }
}

/// An app executor with a store of its own, over a URLSession that follows
/// no redirect. A GET under cacheOnly is answered from the store or misses;
/// under networkOnly it goes to the origin; under default the store answers
/// when it holds the URL. What it stores is its mode's.
private final class StoringExecutor: NSObject, RequestExecutor, URLSessionTaskDelegate, @unchecked Sendable {
    enum Mode {
        /// Keeps a 2xx or 3xx as the origin sent it; a 5xx leaves the entry.
        case keepsWhatTheOriginSent
        /// Wrong: keeps whatever came back, a 5xx included.
        case storesEveryStatus
        /// Wrong: removes the entry on any status but a 2xx or 3xx.
        case dropsOnError
        /// Wrong: keeps a 3xx as a 200 with the 3xx's (empty) body.
        case keepsRedirectsAs200
    }

    let mode: Mode
    private let lock = NSLock()
    private var store: [URL: ExecutorResponse] = [:]
    private var answered: [String] = []
    private lazy var session = URLSession(configuration: {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        return configuration
    }(), delegate: self, delegateQueue: nil)

    init(_ mode: Mode) { self.mode = mode }

    func storeAnswers(path: String) -> Int { lock.withLock { answered.filter { $0 == path }.count } }

    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let policy = request.requestOptions[CachePolicy.Key.self] ?? .default
        if request.method == "GET", policy != .networkOnly, let hit = lock.withLock({ store[request.url] }) {
            lock.withLock { answered.append(request.url.path) }
            return hit
        }
        if request.method == "GET", policy == .cacheOnly { throw ExecutorError.cacheMiss }
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.cachePolicy = .reloadIgnoringLocalCacheData
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        if let body = request.body { urlRequest.httpBody = try body.readAll() }
        let (data, raw) = try await session.data(for: urlRequest)
        let http = raw as! HTTPURLResponse
        var headers: [String: String] = [:]
        for (name, value) in http.allHeaderFields { headers["\(name)"] = "\(value)" }
        let response = ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
        guard request.method == "GET" else { return response }
        lock.withLock {
            let kept = (200...399).contains(http.statusCode)
            switch mode {
            case .keepsWhatTheOriginSent:
                if kept { store[request.url] = response }
            case .storesEveryStatus:
                store[request.url] = response
            case .dropsOnError:
                store[request.url] = kept ? response : nil
            case .keepsRedirectsAs200:
                if (200...299).contains(http.statusCode) {
                    store[request.url] = response
                } else if (300...399).contains(http.statusCode) {
                    store[request.url] = ExecutorResponse(status: 200, headers: headers, body: data, url: http.url)
                }
            }
        }
        return response
    }
}

/// An app's read-retry policy over another executor: an idempotent request
/// answered 5xx is sent up to three more times, after real waits of 100,
/// 200 and 400 ms. Counts the status of every send by path.
private final class SlowRetrying: RequestExecutor, @unchecked Sendable {
    let inner: any RequestExecutor
    private let lock = NSLock()
    private var sent: [(path: String, status: Int)] = []
    init(_ inner: any RequestExecutor) { self.inner = inner }

    func attempts(path: String, statuses: ClosedRange<Int>) -> Int {
        lock.withLock { sent.filter { $0.path == path && statuses.contains($0.status) }.count }
    }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var response = try await send(request)
        for wait in [100, 200, 400] where request.idempotent && (500...599).contains(response.status) {
            try await Task.sleep(nanoseconds: UInt64(wait) * 1_000_000)
            response = try await send(request)
        }
        return response
    }

    private func send(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        lock.withLock { sent.append((request.url.path, response.status)) }
        return response
    }
}

/// Answers a cache-only read with a body that decodes to the same name but is
/// not the bytes the origin sent, as a store that re-encodes what it keeps.
private struct RewritesStoredBodies: RequestExecutor {
    let inner: any RequestExecutor
    init(_ inner: any RequestExecutor) { self.inner = inner }
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        let response = try await inner.execute(request)
        guard request.requestOptions[CachePolicy.Key.self] == .cacheOnly, response.status == 200 else { return response }
        return ExecutorResponse(
            status: 200, headers: response.headers, body: ExecutorTests.rewrittenStoredBody, url: response.url)
    }
}
