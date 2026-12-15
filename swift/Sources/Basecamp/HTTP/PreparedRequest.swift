import Foundation

/// An operation's exact request, built and authorized but not sent, with the
/// decoder for whatever answer comes back (SPEC §13 "Prepared Requests").
///
/// It is for a transfer that must outlive the process that starts it — a
/// background `URLSession` upload — and so cannot run through the SDK's send
/// loop. The app's runtime sends `urlRequest` (with the file `body` names),
/// and hands the answer to ``decode(response:body:)``.
///
/// Nothing here retries, runs hooks or consults the cache: the runtime that
/// sends it owns all of that. `Authorization` is fixed when the request is
/// prepared; one that has expired by the time it is sent comes back 401,
/// which decodes as `BasecampError.auth` — prepare it again.
public struct PreparedRequest<Output: Sendable>: Sendable {
    /// What the call is (SPEC §12).
    public let operation: OperationInfo
    /// The request to send: method, absolute URL on the API origin, and every
    /// header the SDK would send, `Authorization` included unless the client
    /// was built on an app executor (whose runtime authenticates).
    public let urlRequest: URLRequest
    /// The body, which the runtime sends itself: for a background upload,
    /// ``fileURL`` is the file to pass to `uploadTask(with:fromFile:)`.
    public let body: RequestBody?
    private let decoder: @Sendable (Data) throws -> Output
    private let errorRequest: ExecutorRequest

    init(
        operation: OperationInfo, urlRequest: URLRequest, body: RequestBody?,
        errorRequest: ExecutorRequest, decoder: @escaping @Sendable (Data) throws -> Output
    ) {
        self.operation = operation
        self.urlRequest = urlRequest
        self.body = body
        self.errorRequest = errorRequest
        self.decoder = decoder
    }

    /// The file the body reads from, when it is a file.
    public var fileURL: URL? {
        if case .file(let url) = body?.source { return url }
        return nil
    }

    /// Decodes an answer given as its parts: a 2xx is the operation's output,
    /// anything else the `BasecampError` SPEC §6 makes of it.
    public func decode(status: Int, headers: [String: String], body: Data) throws -> Output {
        guard let response = HTTPURLResponse(
            url: urlRequest.url ?? errorRequest.url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)
        else {
            throw BasecampError.usage(message: "Cannot decode HTTP status \(status)", hint: nil)
        }
        return try decode(response: response, body: body)
    }

    /// Decodes the answer a `URLSessionTask` got: its `response` and the
    /// bytes its data delegate collected. A task that finished with an error
    /// has no answer to decode; handle that error first.
    public func decode(response: URLResponse?, body: Data?) throws -> Output {
        try Self.decode(response: response, body: body, errorRequest: errorRequest, decoder: decoder)
    }

    static func decode(
        response: URLResponse?, body: Data?, errorRequest: ExecutorRequest,
        decoder: (Data) throws -> Output
    ) throws -> Output {
        guard let response = response as? HTTPURLResponse else {
            throw BasecampError.usage(
                message: "The request finished without an HTTP response",
                hint: "Check the task's error before decoding its response")
        }
        if let answered = response.url, !isSameResource(answered, errorRequest.url) {
            // A background session follows redirects itself, so the answer can
            // come from another URL, on this origin or another; its 2xx is not
            // this request's. Only the origin is named: a path can be signed.
            throw BasecampError.api(
                message: "The request was answered at another URL, on \(HTTPClient.urlOriginForDisplay(answered.absoluteString)), not the one it was sent to",
                httpStatus: response.statusCode, hint: nil, requestId: nil,
                decodeFailure: nil, retryAfterSeconds: nil)
        }
        let data = body ?? Data()
        guard (200..<300).contains(response.statusCode) else {
            throw BaseService.httpError(data, response, errorRequest)
        }
        return try decoder(data)
    }
}

/// A prepared request renders as its operation, method and URL, the URL as
/// origin and path (SPEC §9), and never as a header: `urlRequest` carries the
/// `Authorization` it was prepared with, and Swift's default rendering of a
/// struct (`print`, interpolation, `dump`) would print it.
extension PreparedRequest: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    private var renderedMethod: String { urlRequest.httpMethod ?? errorRequest.method }
    private var renderedURL: String {
        HTTPClient.stripQueryAndFragment((urlRequest.url ?? errorRequest.url).absoluteString)
    }

    public var description: String {
        "PreparedRequest(\(operation.service).\(operation.operation) \(renderedMethod) \(renderedURL))"
    }

    public var debugDescription: String { description }

    public var customMirror: Mirror {
        Mirror(
            self,
            children: ["operation": operation, "method": renderedMethod, "url": renderedURL],
            displayStyle: .struct)
    }
}

/// Whether two URLs name the same resource: the same origin (scheme, host and
/// port, in any case), the same path once percent-decoded, and the same query.
/// A response's URL is compared this way with the URL its request was sent to,
/// so that a redirected answer is never taken for the request's own.
package func isSameResource(_ answered: URL, _ sent: URL) -> Bool {
    HTTPClient.urlOriginForDisplay(answered.absoluteString).lowercased()
        == HTTPClient.urlOriginForDisplay(sent.absoluteString).lowercased()
        && answered.path == sent.path
        && answered.query == sent.query
}

/// The redirect rule for direct-upload PUTs (SPEC §13 "Prepared Requests"):
/// they are never redirected. Basecamp answers its direct-upload route itself
/// (204, 403 or 404), so a 3xx there comes from something between the app and
/// Basecamp, and following it would send the file, and with a 307 or 308 its
/// headers, somewhere the upload was not addressed.
///
/// The SDK's own `URLSessionTransport` applies it to every direct-upload PUT it
/// sends (`attachments.upload`, `sendPreparedUpload`, `uploadDirectUpload`).
/// An app sending a prepared upload from its own `URLSession` installs it in
/// its task delegate:
///
/// ```swift
/// func urlSession(_ session: URLSession, task: URLSessionTask,
///                 willPerformHTTPRedirection response: HTTPURLResponse,
///                 newRequest request: URLRequest,
///                 completionHandler: @escaping (URLRequest?) -> Void) {
///     completionHandler(DirectUploadRedirects.request(request, redirectedFrom: task.originalRequest))
/// }
/// ```
///
/// URLSession calls that method only for tasks in default and ephemeral
/// sessions; a background session follows redirects without asking. For those,
/// `PreparedUpload.decode(response:request:body:)` refuses an answer from any
/// URL but the one the PUT was sent to, so a redirected upload is never taken
/// for success. That check cannot stop the bytes being sent; only a session
/// that asks can.
///
/// The rule recognizes a request by its shape, a PUT whose path ends in
/// `attachments/direct_uploads/<sgid>.json` (or the bare `<sgid>` bc3 renders
/// in `direct_upload.url`), rather than by a list of the uploads
/// the app has prepared: a delegate sees only the task, often after a relaunch,
/// and since the rule only refuses, a request of the same shape that is not
/// Basecamp's loses nothing but a redirect.
public enum DirectUploadRedirects {
    /// `newRequest` when the redirect may be followed; nil, so the 3xx is the
    /// task's answer, when `originalRequest` is a direct-upload PUT.
    public static func request(_ newRequest: URLRequest, redirectedFrom originalRequest: URLRequest?) -> URLRequest? {
        refusesRedirect(of: originalRequest) ? nil : newRequest
    }

    /// Whether a redirect of `originalRequest` is refused: it is a PUT to the
    /// direct-upload route.
    public static func refusesRedirect(of originalRequest: URLRequest?) -> Bool {
        guard let request = originalRequest, request.httpMethod?.uppercased() == "PUT",
              let components = request.url?.pathComponents, components.count >= 3
        else { return false }
        let tail = components.suffix(3)
        return tail[tail.startIndex] == "attachments" && tail[tail.startIndex + 1] == "direct_uploads"
            && !tail[tail.startIndex + 2].isEmpty && tail[tail.startIndex + 2] != "/"
    }
}
