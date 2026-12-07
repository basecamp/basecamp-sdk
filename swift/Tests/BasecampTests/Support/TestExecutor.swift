import Foundation
@testable import Basecamp
@testable import BasecampSDKCore

/// An app executor for tests: records every request it is handed, and answers
/// through a handler, or through a MockTransport so an existing test server
/// can stand behind the executor path unchanged.
final class TestExecutor: RequestExecutor, @unchecked Sendable {
    private let handler: @Sendable (ExecutorRequest) async throws -> ExecutorResponse
    private let lock = NSLock()
    private var _requests: [ExecutorRequest] = []

    var requests: [ExecutorRequest] { lock.withLock { _requests } }
    var count: Int { requests.count }

    init(handler: @escaping @Sendable (ExecutorRequest) async throws -> ExecutorResponse) {
        self.handler = handler
    }

    /// Answers with the same status, headers and body every time.
    convenience init(status: Int, headers: [String: String] = [:], body: Data = Data()) {
        self.init { _ in ExecutorResponse(status: status, headers: headers, body: body) }
    }

    /// Sends each request through `transport` as the URLRequest it describes.
    convenience init(transport: MockTransport) {
        self.init { request in
            var urlRequest = URLRequest(url: request.url)
            urlRequest.httpMethod = request.method
            for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
            urlRequest.httpBody = try request.body?.readAll()
            let (data, response) = try await transport.data(for: urlRequest)
            let http = response as! HTTPURLResponse
            var headers: [String: String] = [:]
            for (name, value) in http.allHeaderFields {
                headers[String(describing: name)] = String(describing: value)
            }
            return ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
        }
    }

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        lock.withLock { _requests.append(request) }
        return try await handler(request)
    }
}

/// A client on an app executor, at the default HTTPS base URL.
func makeExecutorClient(
    _ executor: any RequestExecutor,
    enableRetry: Bool = true,
    hooks: (any BasecampHooks)? = nil,
    signedDownloadTransport: (any Transport)? = nil
) throws -> BasecampClient {
    try BasecampClient(
        executor: executor, userAgent: "test-suite",
        config: BasecampConfig(baseURL: "https://3.basecampapi.com", enableRetry: enableRetry),
        hooks: hooks, signedDownloadTransport: signedDownloadTransport)
}

/// Options carrying one caller header, for checking that a call threads them
/// to every request it makes.
let tracedOptions = RequestOptions(headers: ["X-Trace": "trace-1"])

/// Every request carried the traced header and its options.
func allTraced(_ requests: [ExecutorRequest]) -> Bool {
    !requests.isEmpty && requests.allSatisfy {
        $0.header("X-Trace") == "trace-1" && $0.requestOptions.headers["X-Trace"] == "trace-1"
    }
}
