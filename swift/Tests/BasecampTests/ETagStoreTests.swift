import XCTest
@testable import Basecamp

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
