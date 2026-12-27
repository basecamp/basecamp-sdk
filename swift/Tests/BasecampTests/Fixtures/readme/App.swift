// The app around the README samples: names they use and don't declare, which
// ReadmeSamplesTests type-checks beside them. Nothing here ever runs.
import Foundation
import Basecamp

func stub<T>() -> T { fatalError() }

var client: BasecampClient { stub() }
var account: AccountClient { stub() }

// Sign-in
var token: String { stub() }
var accountId: String { stub() }
var myTokenProvider: any TokenProvider { stub() }
var myAuthStrategy: any AuthStrategy { stub() }

// Networking
struct AppAuth: Sendable {
    func token() async throws -> String { stub() }
    func refresh() async throws -> Bool { stub() }
}
struct AppCache: Sendable {
    func response(for url: URL) -> ExecutorResponse? { stub() }
    func store(_ response: ExecutorResponse, for url: URL) {}
}
func AppExecutor(session: URLSession, auth: AppAuth, cache: AppCache) -> any RequestExecutor { stub() }
enum MyCachePolicy: Sendable { case cacheOnly }
func cachedResponse(for request: URLRequest) async throws -> (Data, URLResponse) { stub() }
var auth: AppAuth { stub() }
var cache: AppCache { stub() }
var uncached: URLSession { stub() }
var backgroundSession: URLSession { stub() }

// A session delegate's arguments
var task: URLSessionTask { stub() }
var request: URLRequest { stub() }
var completionHandler: (URLRequest?) -> Void { stub() }
var receivedData: Data { stub() }

// Values the app has
var todoId: Int { stub() }
var listId: Int { stub() }
var boardId: Int { stub() }
var calendarID: Int { stub() }
var url: String { stub() }
var link: String { stub() }
var fileURL: URL { stub() }
var savedCompletionURL: String { stub() }
var recording: Recording { stub() }
var notification: BasecampNotification { stub() }
var req: CreateTodoRequest { stub() }
var options: RequestOptions { stub() }
struct PendingTodo { let idempotencyKey: String }
var pendingTodo: PendingTodo { stub() }

// Screens
func show(_ todo: Todo) {}
func show(_ line: CampfireLine) {}
func render(_ todos: ListResult<Todo>) {}
func openInWebView(_ link: String) {}
func route(_ link: String, toAccount accountId: String) {}

// Observability
struct LoggingHooks: BasecampHooks {}
struct MetricsHooks: BasecampHooks {}

// XCTest's, which isn't on the type checker's path
func XCTAssertTrue(_ expression: Bool, _ message: String) {}
