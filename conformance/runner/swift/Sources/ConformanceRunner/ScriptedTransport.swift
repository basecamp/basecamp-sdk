import Basecamp
import ConformanceSupport
import Foundation

/// The runner's own request-option key for a fixture's `requestOptions.probe`.
enum ProbeKey: RequestOptionKey {
    typealias Value = String
}

extension TestCase {
    /// The SDK request options a case asks for; empty when it declares none.
    var sdkRequestOptions: RequestOptions {
        guard let fixture = requestOptions else { return RequestOptions() }
        var options = RequestOptions(headers: fixture.headers ?? [:])
        if let probe = fixture.probe { options = options.with(ProbeKey.self, probe) }
        // Through the SDK's own key (SPEC §13 "Read-Your-Writes Tokens").
        switch fixture.freshness {
        case "require": options = options.with(FreshnessMode.Key.self, .require)
        case "omit": options = options.with(FreshnessMode.Key.self, .omit)
        case "automatic": options = options.with(FreshnessMode.Key.self, .automatic)
        default: break
        }
        return options
    }
}

/// One outbound request captured by the scripted transport.
struct CapturedRequest: @unchecked Sendable {
    /// The full URLRequest as handed to the transport (headers, body, method).
    let request: URLRequest
    /// Monotonic capture time in milliseconds (DispatchTime, immune to
    /// wall-clock adjustments), for delayBetweenRequests assertions.
    let monotonicMs: UInt64

    var method: String { request.httpMethod?.uppercased() ?? "" }
    /// The path as sent, percent-encoding intact. `URL.path` decodes, which
    /// would read a link's `%2F` (one segment) as a `/` (two).
    var path: String {
        guard let url = request.url else { return "" }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath ?? url.path
    }
    /// Path WITH the query string. `path` alone cannot tell `/projects.json`
    /// from `/projects.json?page=2`, so pagination that refetched page 1 was
    /// answered from the queue with page 2's body and passed — three requests,
    /// three pages, all green, while production would have looped on page 1.
    var pathAndQuery: String {
        guard let url = request.url else { return "" }
        guard let query = url.query, !query.isEmpty else { return url.path }
        return "\(url.path)?\(query)"
    }
    /// The query exactly as the SDK sent it, still percent-encoded, for
    /// requestQueryAbsent. Empty when the request had none.
    var rawQuery: String {
        guard let url = request.url else { return "" }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery ?? ""
    }
    var bodyJSON: JSON? { request.httpBody.flatMap { JSON.parse($0) } }

    /// Case-insensitive request-header lookup.
    func header(_ name: String) -> String? {
        request.value(forHTTPHeaderField: name)
    }
}

/// Transport that answers each request from the fixture's scripted response
/// queue, in order, recording every request it sees.
///
/// This is the public `Transport` seam — no `@testable` anywhere. Both
/// `data(for:)` and `dataNoRedirect(for:)` draw from the same queue, so
/// multi-hop flows (downloads) consume entries in wire order exactly like the
/// Kotlin MockEngine port model.
///
/// Neither follows a redirect: a 3xx is handed to the SDK as served, where
/// production's `URLSessionTransport.data(for:)` follows it. So in Swift the
/// pagination redirect cases pin that a 3xx fails a page read, and the walk's
/// origin check after a followed redirect is pinned by the SDK's unit tests
/// (swift/Tests/BasecampTests/PageReadTests.swift), which serve the response
/// URL a followed redirect leaves behind.
final class ScriptedTransport: Transport, @unchecked Sendable {
    private let lock = NSLock()
    private let responses: [MockResponse]
    /// When the fixture advertises Link rel="next" headers the SDK will
    /// auto-paginate past the scripted queue; answer the overflow with an
    /// empty terminal page instead of an error, mirroring the Kotlin runner.
    private let autoPaginates: Bool
    private var _captured: [CapturedRequest] = []
    private var served = 0
    /// The second origin, which `{{foreignOrigin}}` resolves to. This
    /// transport answers every URL, so a request there is served from the same
    /// queue, in the same order, and captured like any other;
    /// `foreignRequestCount` adds only that it reached that origin.
    let foreignOrigin: String
    private let foreignKey: String?

    init(responses: [MockResponse], autoPaginates: Bool, foreignOrigin: String) {
        self.responses = responses
        self.autoPaginates = autoPaginates
        self.foreignOrigin = foreignOrigin
        self.foreignKey = URL(string: foreignOrigin).map(originKey)
    }

    /// How many captured requests went to the foreign origin.
    var foreignRequestCount: Int {
        lock.withLock {
            _captured.filter { $0.request.url.map(originKey) == foreignKey }.count
        }
    }

    var captured: [CapturedRequest] {
        lock.withLock { _captured }
    }

    /// Whether `request` went to the foreign origin.
    func isForeign(_ request: CapturedRequest) -> Bool {
        foreignKey != nil && request.request.url.map(originKey) == foreignKey
    }

    var requestCount: Int {
        lock.withLock { _captured.count }
    }

    /// The fixture index of the last consumed queue entry, or nil when no
    /// entry (or only synthetic overflow pages) served the final request.
    var lastConsumedIndex: Int? {
        lock.withLock {
            let last = served - 1
            return (last >= 0 && last < responses.count) ? last : nil
        }
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await serve(request)
    }

    /// The probe seam (SPEC §13): standing in for an app's transport, it
    /// reads the runner-owned `ProbeKey` value the SDK carried here unread and
    /// reflects it into `X-Conformance-Probe`, so a `headerInjected` assertion
    /// at each index proves the value reached the transport on that request.
    func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
        guard let probe = requestOptions[ProbeKey.self] else { return try await serve(request) }
        var probed = request
        probed.setValue(probe, forHTTPHeaderField: "X-Conformance-Probe")
        return try await serve(probed)
    }

    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await serve(request)
    }

    /// Download hop 2 is served from the same queue, in wire order, so this
    /// transport names itself: it adds nothing to a request (the probe header
    /// rides only the request-options entry point). Without it, hop 2 would
    /// leave for the network on the SDK's bare session (SPEC §14 "Hop
    /// Transports").
    var signedDownloadTransport: any Transport { self }

    private static func readAll(_ stream: InputStream) throws -> Data {
        stream.open()
        defer { stream.close() }
        var out = Data()
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            let n = stream.read(&buffer, maxLength: buffer.count)
            if n == 0 { break }
            // A body that couldn't be read must not pass as a shorter one.
            guard n > 0 else { throw stream.streamError ?? URLError(.cannotDecodeRawData) }
            out.append(buffer, count: n)
        }
        return out
    }

    private func serve(_ incoming: URLRequest) async throws -> (Data, URLResponse) {
        // A streamed body (a file or stream upload) is read here, once, so
        // requestBodyRaw sees its bytes however many assertions ask.
        var request = incoming
        if request.httpBody == nil, let stream = request.httpBodyStream {
            request.httpBodyStream = nil
            request.httpBody = try Self.readAll(stream)
        }
        let index: Int? = lock.withLock {
            _captured.append(CapturedRequest(
                request: request,
                monotonicMs: DispatchTime.now().uptimeNanoseconds / 1_000_000
            ))
            let i = served
            served += 1
            return i < responses.count ? i : nil
        }

        let url = request.url ?? URL(string: "http://localhost:3000/")!

        guard let index else {
            if autoPaginates {
                // Terminal empty page: no Link header ends pagination cleanly.
                return (
                    Data("[]".utf8),
                    HTTPURLResponse(
                        url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                        headerFields: ["Content-Type": "application/json"])!
                )
            }
            return (
                Data(#"{"error": "No more mock responses"}"#.utf8),
                HTTPURLResponse(
                    url: url, statusCode: 500, httpVersion: "HTTP/1.1",
                    headerFields: ["Content-Type": "application/json"])!
            )
        }

        let mock = responses[index]

        if mock.delayMs > 0 {
            try await Task.sleep(nanoseconds: UInt64(mock.delayMs) * 1_000_000)
        }

        // Genuine transport failure for this queued entry: throw a plain
        // URLError (NOT a BasecampError — the SDK rethrows those untouched,
        // which would bypass the network-retry path under test).
        if mock.isNetworkError {
            throw URLError(.networkConnectionLost)
        }

        var headerFields = ["Content-Type": "application/json"]
        // Resolved at serve time: a `{{httpdate+Ns}}` value is relative to
        // NOW, not to when the fixture was loaded.
        for (key, value) in mock.allHeaders {
            headerFields[key] = try resolveHeaderValue(value, now: Date(), foreignOrigin: foreignOrigin)
        }

        let body: Data
        if let fixtureBody = mock.body {
            body = try Self.normalize(fixtureBody, status: mock.status).serialized()
        } else {
            body = Data()
        }

        // The fixture schema guarantees a status on every non-networkError
        // entry; the runner backstop re-checks before dispatch.
        let response = HTTPURLResponse(
            url: url, statusCode: mock.status ?? 200,
            httpVersion: "HTTP/1.1", headerFields: headerFields)!
        return (body, response)
    }

    /// Unwraps `{"key": [...]}` single-key array wrappers: some fixtures wrap
    /// list bodies in an object, but the SDK's list operations decode a raw
    /// JSON array (same normalization as the Kotlin runner).
    ///
    /// SUCCESS bodies only. An error body with one array-valued key is the
    /// unwrapped Rails field map (`{"payload_url": ["is not a valid URL"]}`),
    /// and unwrapping it rewrites the fixture on the wire — the SDK then sees a
    /// bare array, finds no field errors, and reports the generic status text.
    /// Kotlin took the status guard in #549; this port predated it.
    private static func normalize(_ body: JSON, status: Int?) -> JSON {
        guard (status ?? 200) < 400 else { return body }
        if let object = body.objectValue, object.count == 1,
           let sole = object.values.first, sole.arrayValue != nil {
            return sole
        }
        return body
    }
}
