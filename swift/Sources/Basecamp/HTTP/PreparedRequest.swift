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
        if let answered = response.url,
           HTTPClient.urlOriginForDisplay(answered.absoluteString).lowercased()
            != HTTPClient.urlOriginForDisplay(errorRequest.url.absoluteString).lowercased() {
            // A background session follows redirects itself, so the answer can
            // come from another origin; its 2xx is not this request's.
            throw BasecampError.api(
                message: "The request was answered by \(HTTPClient.urlOriginForDisplay(answered.absoluteString)), not the API's origin",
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
