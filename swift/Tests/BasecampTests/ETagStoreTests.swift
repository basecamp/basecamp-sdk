import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// The ETag cache as the store a cacheOnly read and observe use (SPEC §13
/// "Cache Policy and Reactive Reads", §17): keyed by identity as well as
/// URL, carrying a walk's headers, evicted on a refusal, and telling observe
/// when the origin said not modified.
final class ETagStoreTests: XCTestCase {
    private static let account = "999999999"
    private static let listURL = "https://3.basecampapi.com/999999999/todolists/1/todos.json"
    private static let cacheOnly = RequestOptions().with(CachePolicy.Key.self, .cacheOnly)

    private static func todo(_ id: Int) -> [String: Any] { fullTodoJSON(id: id) }

    private static func json(_ value: Any) -> Data { try! JSONSerialization.data(withJSONObject: value) }

    /// A two-page todo list: page 1 links to page 2, X-Total-Count 3. Page 2
    /// carries an ETag only when \`pageTwoETag\`. A request whose
    /// If-None-Match matches is answered 304.
    private static func twoPageList(pageTwoETag: Bool = true) -> MockTransport {
        MockTransport { request in
            let url = request.url!.absoluteString
            let isPageTwo = request.url?.query?.contains("page=2") == true
            let etag = isPageTwo ? #""p2""# : #""p1""#
            if request.value(forHTTPHeaderField: "If-None-Match") == etag {
                return (Data(), makeHTTPResponse(url: url, statusCode: 304, headers: ["ETag": etag]))
            }
            if isPageTwo {
                return (json([todo(3)]), makeHTTPResponse(
                    url: url, headers: pageTwoETag ? ["ETag": etag, "X-Total-Count": "3"] : ["X-Total-Count": "3"]))
            }
            return (json([todo(1), todo(2)]), makeHTTPResponse(url: url, headers: [
                "ETag": etag, "X-Total-Count": "3",
                "Link": "<\(Self.listURL)?page=2>; rel=\"next\"",
            ]))
        }
    }

    // MARK: - (a) identity

    func testACacheOnlyReadNeverServesAnotherIdentitysEntry() async throws {
        let token = TokenBox("alice")
        let transport = MockTransport { request in
            (Self.json(Self.todo(42)), makeHTTPResponse(url: request.url!.absoluteString, headers: ["ETag": #""v1""#]))
        }
        let todos = BasecampClient(
            auth: BoxedBearerAuth(token: token), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: false, enableCache: true),
            transport: transport
        ).forAccount(Self.account).todos
        _ = try await todos.get(todoId: 42)
        let hit = try await todos.get(todoId: 42, requestOptions: Self.cacheOnly)
        XCTAssertEqual(hit.id, 42, "same identity: a hit")

        token.value = "bob"
        do {
            _ = try await todos.get(todoId: 42, requestOptions: Self.cacheOnly)
            XCTFail("another identity's entry was served")
        } catch let error as BasecampError {
            guard case .cacheMiss = error else { return XCTFail("expected cacheMiss, got \(error)") }
        }
        _ = try await todos.get(todoId: 42)
        let validated = try XCTUnwrap(transport.requests.last?.request)
        XCTAssertNil(validated.value(forHTTPHeaderField: "If-None-Match"), "nor its validator sent")
        XCTAssertEqual(transport.requests.count, 2, "the cache-only reads sent nothing")
    }

    // MARK: - (b) a walk through the store

    func testACacheOnlyWalkIsAnsweredFromTheStoreWithItsLinkAndTotal() async throws {
        let transport = Self.twoPageList()
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account).todos
        let warm = try await todos.list(todolistId: 1)
        XCTAssertEqual(warm.items.count, 3)
        XCTAssertEqual(transport.requests.count, 2)

        let cached = try await todos.list(todolistId: 1, requestOptions: Self.cacheOnly)

        XCTAssertEqual(cached.items.map(\.id), [1, 2, 3])
        XCTAssertEqual(cached.meta.totalCount, 3)
        XCTAssertEqual(transport.requests.count, 2, "both pages from the store, nothing sent")
    }

    func testACacheOnlyWalkMissesOnAPageNotStored() async throws {
        let transport = Self.twoPageList(pageTwoETag: false)
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account).todos
        _ = try await todos.list(todolistId: 1)

        do {
            _ = try await todos.list(todolistId: 1, requestOptions: Self.cacheOnly)
            XCTFail("page 2 was never stored")
        } catch let error as BasecampError {
            guard case .cacheMiss = error else { return XCTFail("expected cacheMiss, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 2, "the miss on page 2 sent nothing")
    }

    func testAFollowUpPageIsRevalidatedAndAnsweredFromTheStoreOn304() async throws {
        let transport = Self.twoPageList()
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account).todos
        _ = try await todos.list(todolistId: 1)

        let again = try await todos.list(todolistId: 1)

        XCTAssertEqual(again.items.map(\.id), [1, 2, 3], "both 304s answered with the stored pages")
        XCTAssertEqual(transport.requests.count, 4)
        XCTAssertEqual(transport.requests.last?.request.value(forHTTPHeaderField: "If-None-Match"), #""p2""#)
        XCTAssertEqual(again.meta.totalCount, 3)
    }

    // MARK: - (c) stale on error

    func testARefusalEvictsTheEntryAndAnOutageKeepsIt() async throws {
        for (status, evicts) in [(401, true), (403, true), (404, true), (410, true), (503, false)] {
            let answer = StatusBox(200)
            let transport = MockTransport { request in
                let code = answer.value
                return (code == 200 ? Self.json(Self.todo(42)) : Data("{}".utf8),
                        makeHTTPResponse(url: request.url!.absoluteString, statusCode: code, headers: ["ETag": #""v1""#]))
            }
            let todos = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account).todos
            _ = try await todos.get(todoId: 42)
            answer.value = status
            _ = try? await todos.get(todoId: 42)

            let hit = (try? await todos.get(todoId: 42, requestOptions: Self.cacheOnly)) != nil
            XCTAssertEqual(hit, !evicts, "after \(status)")
        }
    }

    // MARK: - (d) observe's notModified

    func testObserveReportsNotModifiedWhenTheStoreAnsweredA304() async throws {
        let transport = MockTransport { request in
            let url = request.url!.absoluteString
            if request.value(forHTTPHeaderField: "If-None-Match") == #""v1""# {
                return (Data(), makeHTTPResponse(url: url, statusCode: 304, headers: ["ETag": #""v1""#]))
            }
            return (Self.json(Self.todo(42)), makeHTTPResponse(url: url, headers: ["ETag": #""v1""#]))
        }
        let account = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account)
        let read: @Sendable (RequestOptions) async throws -> Todo = { try await account.todos.get(todoId: 42, requestOptions: $0) }

        var first: [Bool] = []
        for try await emission in account.observe(read) { first.append(emission.notModified) }
        var second: [(Observed<Todo>.Source, Bool)] = []
        for try await emission in account.observe(read) { second.append((emission.source, emission.notModified)) }

        XCTAssertEqual(first, [false], "a 200 is not notModified")
        XCTAssertEqual(second.map(\.0), [.cache, .network])
        XCTAssertEqual(second.map(\.1), [false, true])
    }

    // MARK: - Round 4: one narrowing rule, the validated pair, the final URL

    private static func warmTodoClient() -> (MockTransport, TodosService) {
        let transport = MockTransport { request in
            (Self.json(Self.todo(42)), makeHTTPResponse(url: request.url!.absoluteString, headers: ["ETag": #""v1""#]))
        }
        return (transport, makeTestClient(transport: transport, enableCache: true).forAccount(Self.account).todos)
    }

    func testTheStoreStepsAsideForACallerHeaderAndACacheOnlyReadThenMissesWithNoSend() async throws {
        let (transport, todos) = Self.warmTodoClient()
        _ = try await todos.get(todoId: 42)

        let traced = RequestOptions(headers: ["X-Trace": "1"])
        _ = try await todos.get(todoId: 42, requestOptions: traced)
        XCTAssertNil(transport.requests.last?.request.value(forHTTPHeaderField: "If-None-Match"), "no validator")
        do {
            _ = try await todos.get(todoId: 42, requestOptions: traced.with(CachePolicy.Key.self, .cacheOnly))
            XCTFail("the store stepped aside, so a cache-only read misses")
        } catch let error as BasecampError {
            guard case .cacheMiss = error else { return XCTFail("expected cacheMiss, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 2, "the miss sent nothing")
    }

    func testTheStoreStepsAsideForConfigureAfterConfigureIsChecked() async throws {
        let (transport, todos) = Self.warmTodoClient()
        _ = try await todos.get(todoId: 42)

        var tagged = RequestOptions().with(CachePolicy.Key.self, .cacheOnly)
        tagged.configure = { $0.setValue("1", forHTTPHeaderField: "X-Tag") }
        do {
            _ = try await todos.get(todoId: 42, requestOptions: tagged)
            XCTFail("expected cacheMiss")
        } catch let error as BasecampError {
            guard case .cacheMiss = error else { return XCTFail("expected cacheMiss, got \(error)") }
        }

        var moved = RequestOptions().with(CachePolicy.Key.self, .cacheOnly)
        moved.configure = { $0.url = URL(string: "https://evil.example/x") }
        do {
            _ = try await todos.get(todoId: 42, requestOptions: moved)
            XCTFail("expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("configure moving the origin is still refused, got \(error)") }
        }
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testObservesCachePassWithACallerHeaderNeverReachesTheOrigin() async throws {
        let (transport, _) = Self.warmTodoClient()
        var sources: [Observed<Todo>.Source] = []
        let client = makeTestClient(transport: transport, enableCache: true)
        let scoped = client.forAccount(Self.account)
        _ = try await scoped.todos.get(todoId: 42)
        let before = transport.requests.count
        for try await emission in scoped.observe(requestOptions: RequestOptions(headers: ["X-Trace": "1"]), {
            try await scoped.todos.get(todoId: 42, requestOptions: $0)
        }) { sources.append(emission.source) }
        XCTAssertEqual(sources, [.network])
        XCTAssertEqual(transport.requests.count, before + 1, "only the network pass was sent")
        for request in transport.requests.suffix(1) {
            XCTAssertNotEqual(request.request.value(forHTTPHeaderField: "Cache-Control"), "only-if-cached")
        }
    }

    func testA304IsAnsweredFromThePairItsValidatorCameFrom() async throws {
        // While the conditional read is in flight, another read stores a
        // newer response under the same key. The 304 answers the old
        // validator, so it must return the old body.
        let replaced = Flag()
        let holder = ClientHolder()
        let transport = MockTransport { request in
            let url = request.url!.absoluteString
            if request.value(forHTTPHeaderField: "If-None-Match") == #""v1""#, !replaced.isSet {
                replaced.set()
                _ = try await holder.todos?.get(todoId: 42)
                return (Data(), makeHTTPResponse(url: url, statusCode: 304, headers: ["ETag": #""v1""#]))
            }
            var json = Self.todo(42)
            json["content"] = replaced.isSet ? "v2" : "v1"
            return (Self.json(json), makeHTTPResponse(url: url, headers: ["ETag": replaced.isSet ? #""v2""# : #""v1""#]))
        }
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account).todos
        holder.todos = todos
        _ = try await todos.get(todoId: 42)

        let revalidated = try await todos.get(todoId: 42)

        XCTAssertEqual(revalidated.content, "v1", "the 304 confirmed v1, not what was stored meanwhile")
    }

    func testAHitAnswersWithTheURLTheEntryCameFrom() async throws {
        let final = "https://3.basecampapi.com/999999999/todos/42/moved"
        let transport = MockTransport { _ in
            (Self.json(Self.todo(42)), makeHTTPResponse(url: final, headers: ["ETag": #""v1""#]))
        }
        let client = makeTestClient(transport: transport, enableCache: true)
        let url = "https://3.basecampapi.com/999999999/todos/42.json"
        _ = try await client.httpClient.performRequest(method: "GET", url: url)

        let (_, hit) = try await client.httpClient.performRequest(method: "GET", url: url, requestOptions: Self.cacheOnly)

        XCTAssertEqual(hit.url?.absoluteString, final)
        XCTAssertEqual(transport.requests.count, 1)
    }

    // MARK: - Round 5: merge reads revalidate, a foreign 304, mixed passes

    /// A todo server whose current version is `version`: a matching
    /// If-None-Match is a 304, a GET otherwise the current body under its
    /// ETag, a PUT echoes the todo, and `gone` answers every GET 404.
    private final class VersionedTodo: @unchecked Sendable {
        private let lock = NSLock()
        private var _version = "v1"
        private var _gone = false
        var version: String { get { lock.withLock { _version } } set { lock.withLock { _version = newValue } } }
        var gone: Bool { get { lock.withLock { _gone } } set { lock.withLock { _gone = newValue } } }

        lazy var transport = MockTransport { [unowned self] request in
            let url = request.url!.absoluteString
            let etag = "\"\(self.version)\""
            if request.httpMethod == "PUT" {
                return (ETagStoreTests.json(ETagStoreTests.todo(42)), makeHTTPResponse(url: url))
            }
            if self.gone { return (Data("{}".utf8), makeHTTPResponse(url: url, statusCode: 404)) }
            if request.value(forHTTPHeaderField: "If-None-Match") == etag {
                return (Data(), makeHTTPResponse(url: url, statusCode: 304, headers: ["ETag": etag]))
            }
            var json = ETagStoreTests.todo(42)
            json["content"] = self.version
            return (ETagStoreTests.json(json), makeHTTPResponse(url: url, headers: ["ETag": etag]))
        }
    }

    func testAMergeReadRevalidatesThroughTheStoreAndRefreshesIt() async throws {
        let server = VersionedTodo()
        let todos = makeTestClient(transport: server.transport, enableCache: true).forAccount(Self.account).todos
        _ = try await todos.get(todoId: 42)
        server.version = "v2"

        _ = try await todos.update(todoId: 42, req: UpdateTodoRequest(content: "edited"))

        let reads = server.transport.requests.filter { $0.request.httpMethod == "GET" }
        XCTAssertEqual(reads.count, 2)
        let read = try XCTUnwrap(reads.last?.request)
        XCTAssertEqual(read.value(forHTTPHeaderField: "If-None-Match"), #""v1""#, "the merge read sent the store's validator")
        XCTAssertEqual(read.value(forHTTPHeaderField: "Cache-Control"), "no-cache", "and still no-cache for caches below")
        let cached = try await todos.get(todoId: 42, requestOptions: Self.cacheOnly)
        XCTAssertEqual(cached.content, "v2", "the merge read's answer refreshed the store")
    }

    func testAMergeReadRefusedByTheOriginEvictsTheEntry() async throws {
        let server = VersionedTodo()
        let todos = makeTestClient(transport: server.transport, enableCache: true).forAccount(Self.account).todos
        _ = try await todos.get(todoId: 42)
        server.gone = true

        _ = try? await todos.update(todoId: 42, req: UpdateTodoRequest(content: "edited"))

        do {
            _ = try await todos.get(todoId: 42, requestOptions: Self.cacheOnly)
            XCTFail("a 404 to the merge read evicts the entry")
        } catch let error as BasecampError {
            guard case .cacheMiss = error else { return XCTFail("expected cacheMiss, got \(error)") }
        }
    }

    func testAMergeReadWithACallerHeaderStillStepsAsideFromTheStore() async throws {
        let server = VersionedTodo()
        let todos = makeTestClient(transport: server.transport, enableCache: true).forAccount(Self.account).todos
        _ = try await todos.get(todoId: 42)
        server.version = "v2"

        _ = try await todos.update(
            todoId: 42, req: UpdateTodoRequest(content: "edited"), requestOptions: RequestOptions(headers: ["X-Trace": "1"]))

        let reads = server.transport.requests.filter { $0.request.httpMethod == "GET" }
        XCTAssertEqual(reads.count, 2)
        XCTAssertNil(reads.last?.request.value(forHTTPHeaderField: "If-None-Match"), "no validator with a caller header")
        let cached = try await todos.get(todoId: 42, requestOptions: Self.cacheOnly)
        XCTAssertEqual(cached.content, "v1", "nor did its answer go into the store")
    }

    func testA304FromAnotherOriginIsNotAnsweredFromTheStore() async throws {
        // A cross-origin hop drops the validator, so a 304 from there does
        // not answer it: it is the foreign host's 3xx, never the entry.
        let transport = MockTransport { request in
            if request.value(forHTTPHeaderField: "If-None-Match") != nil {
                return (Data(), makeHTTPResponse(url: "https://cdn.example/todos/42", statusCode: 304, headers: ["ETag": #""v1""#]))
            }
            return (Self.json(Self.todo(42)), makeHTTPResponse(url: request.url!.absoluteString, headers: ["ETag": #""v1""#]))
        }
        let todos = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account).todos
        _ = try await todos.get(todoId: 42)

        do {
            _ = try await todos.get(todoId: 42)
            XCTFail("a foreign 304 was answered from the store")
        } catch let error as BasecampError {
            guard case .api(_, let status, _, _, _, _) = error else { return XCTFail("expected api, got \(error)") }
            XCTAssertEqual(status, 304)
        }
    }

    func testAPassMixingAStore304WithARequestTheStoreDidNotHandleIsNotNotModified() async throws {
        let transport = MockTransport { request in
            let url = request.url!.absoluteString
            if request.value(forHTTPHeaderField: "If-None-Match") == #""v1""# {
                return (Data(), makeHTTPResponse(url: url, statusCode: 304, headers: ["ETag": #""v1""#]))
            }
            return (Self.json(Self.todo(42)), makeHTTPResponse(url: url, headers: ["ETag": #""v1""#]))
        }
        let scoped = makeTestClient(transport: transport, enableCache: true).forAccount(Self.account)
        _ = try await scoped.todos.get(todoId: 42)

        var flags: [Bool] = []
        for try await emission in scoped.observe({ options in
            var traced = options
            traced.headers["X-Trace"] = "1"
            _ = try await scoped.todos.get(todoId: 43, requestOptions: traced)
            return try await scoped.todos.get(todoId: 42, requestOptions: options)
        }) where emission.source == .network { flags.append(emission.notModified) }

        XCTAssertEqual(flags, [false], "one request in the pass was answered fresh")
    }

    // MARK: - M5: only-if-cached is read from the request as sent

    func testA504IsACacheMissOnlyWhenTheRequestAsSentCarriedOnlyIfCached() async throws {
        let transport = MockTransport(statusCode: 504)
        let projects = makeTestClient(transport: transport).forAccount(Self.account).projects

        var removed = RequestOptions().with(CachePolicy.Key.self, .cacheOnly)
        removed.configure = { $0.setValue(nil, forHTTPHeaderField: "Cache-Control") }
        do {
            _ = try await projects.list(requestOptions: removed)
            XCTFail("expected an error")
        } catch let error as BasecampError {
            guard case .api(_, 504, _, _, _, _) = error else { return XCTFail("configure removed only-if-cached: expected api 504, got \(error)") }
        }

        var added = RequestOptions()
        added.configure = { $0.setValue("only-if-cached", forHTTPHeaderField: "Cache-Control") }
        do {
            _ = try await projects.list(requestOptions: added)
            XCTFail("expected an error")
        } catch let error as BasecampError {
            guard case .cacheMiss(_, 504) = error else { return XCTFail("configure added only-if-cached: expected cacheMiss, got \(error)") }
        }
    }
}


/// A walk's next link under an app executor (SPEC §13, §8): resolved against
/// the page's final URL, validated against the configured base URL with the
/// default stack's check and error.
final class ExecutorWalkTests: XCTestCase {
    private static let listURL = "https://3.basecampapi.com/999999999/todolists/1/todos.json"

    private static func page(_ ids: [Int], url: String?, link: String?) -> ExecutorResponse {
        var headers = ["X-Total-Count": "3"]
        if let link { headers["Link"] = "<\(link)>; rel=\"next\"" }
        return ExecutorResponse(
            status: 200, headers: headers,
            body: try! JSONSerialization.data(withJSONObject: ids.map { fullTodoJSON(id: $0) }),
            url: url.flatMap(URL.init(string:)))
    }

    private func walk(_ executor: TestExecutor) async throws -> ListResult<Todo> {
        try await makeExecutorClient(executor).forAccount("999999999").todos.list(todolistId: 1)
    }

    func testARelativeLinkAfterARedirectOffOriginIsRefusedAsTheDefaultStackRefusesIt() async throws {
        let foreign = "https://cdn.example/x/todos.json"
        let executor = TestExecutor { request in
            request.url.query == nil ? Self.page([1, 2], url: foreign, link: "?page=2") : Self.page([3], url: nil, link: nil)
        }
        var executorError: BasecampError?
        do { _ = try await walk(executor) } catch let error as BasecampError { executorError = error }

        let transport = MockTransport { request in
            (try JSONSerialization.data(withJSONObject: [fullTodoJSON(id: 1)]), makeHTTPResponse(
                url: request.url!.absoluteString,
                headers: ["Link": "<\(foreign)?page=2>; rel=\"next\""]))
        }
        var defaultError: BasecampError?
        do { _ = try await makeTestClient(transport: transport).forAccount("999999999").todos.list(todolistId: 1) }
        catch let error as BasecampError { defaultError = error }

        let refused = try XCTUnwrap(executorError, "the walk was refused")
        XCTAssertEqual(String(describing: refused), String(describing: try XCTUnwrap(defaultError)))
        XCTAssertEqual(executor.count, 1, "the foreign page was never asked for")
        XCTAssertEqual(transport.requests.count, 1)
    }

    func testAnAbsoluteLinkBackToTheAPIOriginAfterARedirectIsFollowed() async throws {
        let executor = TestExecutor { request in
            request.url.query == nil
                ? Self.page([1, 2], url: "https://cdn.example/x/todos.json", link: "\(Self.listURL)?page=2")
                : Self.page([3], url: nil, link: nil)
        }
        let result = try await walk(executor)
        XCTAssertEqual(result.items.map(\.id), [1, 2, 3])
        XCTAssertEqual(executor.requests.map(\.url.absoluteString), [Self.listURL, "\(Self.listURL)?page=2"])
    }

    func testARelativeLinkResolvesAgainstTheExecutorsFinalURL() async throws {
        let moved = "https://3.basecampapi.com/999999999/moved/todos.json"
        let executor = TestExecutor { request in
            request.url.query == nil ? Self.page([1, 2], url: moved, link: "?page=2") : Self.page([3], url: nil, link: nil)
        }
        let result = try await walk(executor)
        XCTAssertEqual(result.items.count, 3)
        XCTAssertEqual(executor.requests.last?.url.absoluteString, "\(moved)?page=2")
    }
}

final class TokenBox: @unchecked Sendable {
    private let lock = NSLock()
    private var current: String
    init(_ value: String) { current = value }
    var value: String {
        get { lock.withLock { current } }
        set { lock.withLock { current = newValue } }
    }
}

final class StatusBox: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Int
    init(_ value: Int) { current = value }
    var value: Int {
        get { lock.withLock { current } }
        set { lock.withLock { current = newValue } }
    }
}

/// A bearer strategy whose token can change under a live client: a reused
/// client signed in as someone else.
struct BoxedBearerAuth: AuthStrategy {
    let token: TokenBox
    func authenticate(_ request: inout URLRequest) async throws {
        request.setValue("Bearer \(token.value)", forHTTPHeaderField: "Authorization")
    }
}

final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var isSet: Bool { lock.withLock { value } }
    func set() { lock.withLock { value = true } }
}

final class ClientHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var _todos: TodosService?
    var todos: TodosService? {
        get { lock.withLock { _todos } }
        set { lock.withLock { _todos = newValue } }
    }
}
