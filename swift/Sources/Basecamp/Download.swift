import Foundation

/// Result of downloading file content from a URL.
public struct DownloadResult: Sendable {
    /// Raw file content.
    public let body: Data
    /// MIME type of the file.
    public let contentType: String
    /// Size in bytes, or -1 if unknown.
    public let contentLength: Int64
    /// Filename extracted from the URL.
    public let filename: String

    public init(body: Data, contentType: String, contentLength: Int64, filename: String) {
        self.body = body
        self.contentType = contentType
        self.contentLength = contentLength
        self.filename = filename
    }
}

/// Where a file can be fetched from, for a while: what
/// ``AccountClient/resolveDownloadURL(_:)`` returns.
public struct DownloadLocation: Sendable {
    /// The temporary storage address. It is a credential: anyone who has it can
    /// download the file until it expires, so never log or save it. Printing a
    /// location renders it as `[REDACTED]`.
    public let url: URL
    /// Filename extracted from the URL.
    public let filename: String

    public init(url: URL, filename: String) {
        self.url = url
        self.filename = filename
    }
}

extension DownloadLocation: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// `url` as [REDACTED] (SPEC.md §9).
    public var customMirror: Mirror {
        Mirror(self, children: ["url": RedactedValue(), "filename": filename], displayStyle: .struct)
    }

    public var description: String { SensitiveRendering.describe("DownloadLocation", customMirror) }

    public var debugDescription: String { description }
}

/// Extracts a filename from the last path segment of a URL.
/// Falls back to "download" if the URL is unparseable or has no path segments.
public func filenameFromURL(_ rawURL: String) -> String {
    guard !rawURL.isEmpty, let url = URL(string: rawURL) else {
        return "download"
    }
    // A trailing slash means directory-style URL — no filename to extract.
    // url.path strips trailing slashes, so check the raw URL string instead.
    let pathPart = rawURL.components(separatedBy: "?").first ?? rawURL
    guard !pathPart.hasSuffix("/") else {
        return "download"
    }
    let segments = url.pathComponents.filter { $0 != "/" }
    guard let last = segments.last, !last.isEmpty, last != ".", last != "/" else {
        return "download"
    }
    return last.removingPercentEncoding ?? last
}

extension AccountClient {
    /// Downloads file content from any API-routable download URL.
    ///
    /// Handles the full download flow: URL rewriting to the configured API host,
    /// authenticated first hop (which typically 302s to a signed download URL),
    /// and unauthenticated second hop to fetch the actual file content. Neither
    /// hop follows a redirect on its own: hop 1's is the dispatch to hop 2, and
    /// a redirect on hop 2 is an error (SPEC §14 "Hop-2 Redirect Policy").
    ///
    /// The first hop retries under the SPEC §14 policy — network errors plus
    /// {429, 502, 503, 504}, never 500 — with exponential backoff, honoring
    /// `Retry-After` at every status in that set, over a fixed three attempts when
    /// ``BasecampConfig/enableRetry`` is true and exactly one when it is false.
    /// Every attempt is authenticated. The second hop is exempt: no retry, and
    /// no credentials on the signed URL.
    ///
    /// The whole file is returned in memory. For a large one, call
    /// ``resolveDownloadURL(_:)`` and stream it to disk with your own `URLSession`.
    ///
    /// - Parameter rawURL: Absolute download URL (e.g., from bc-attachment elements).
    /// - Returns: A ``DownloadResult`` with body, content type, content length, and filename.
    /// - Throws: ``BasecampError/usage(message:hint:)`` if rawURL is empty or not absolute.
    public func downloadURL(_ rawURL: String) async throws -> DownloadResult {
        try await withDownloadHop1("DownloadURL", rawURL) { data, httpResponse, rewrittenURL in
            let statusCode = httpResponse.statusCode

            switch statusCode {
            case 301, 302, 303, 307, 308:
                // Redirect — extract Location, proceed to hop 2
                guard let location = httpResponse.value(forHTTPHeaderField: "Location"),
                      !location.isEmpty else {
                    // A hop-1 response, so its Retry-After rides on the error
                    // like any other status's (SPEC §6 Status Mapping).
                    throw BasecampError.api(
                        message: "redirect \(statusCode) with no Location header",
                        httpStatus: statusCode, hint: nil, requestId: nil, decodeFailure: nil,
                        retryAfterSeconds: BasecampError.parseRetryAfter(
                            httpResponse.value(forHTTPHeaderField: "Retry-After"))
                    )
                }

                // Resolve relative Location against the rewritten API URL
                let resolvedLocation = resolveURL(base: rewrittenURL, target: location)

                // Hop 2: fetch from signed URL (no auth, no hooks), on the
                // transport's signedDownloadTransport — never the caller's
                // transport itself, never through an executor (SPEC §14 "Hop
                // Transports").
                let (signedData, signedResponse) = try await httpClient.fetchSignedDownload(url: resolvedLocation)

                // The transport's no-redirect entry point hands a redirect back: the
                // signed URL is the one destination the API host named, and its
                // Location is never dialled (#805).
                if [301, 302, 303, 307, 308].contains(signedResponse.statusCode) {
                    throw BasecampError.api(
                        message: "redirect \(signedResponse.statusCode) on the signed download hop is not followed",
                        httpStatus: signedResponse.statusCode, hint: nil, requestId: nil, decodeFailure: nil, retryAfterSeconds: nil
                    )
                }

                guard signedResponse.statusCode >= 200 && signedResponse.statusCode < 300 else {
                    throw BasecampError.api(
                        message: "download failed with status \(signedResponse.statusCode)",
                        httpStatus: signedResponse.statusCode, hint: nil, requestId: nil, decodeFailure: nil, retryAfterSeconds: nil
                    )
                }

                return DownloadResult(
                    body: signedData,
                    contentType: signedResponse.value(forHTTPHeaderField: "Content-Type") ?? "",
                    contentLength: parseContentLength(signedResponse.value(forHTTPHeaderField: "Content-Length")),
                    filename: filenameFromURL(rawURL)
                )

            case 200..<300:
                // Direct download — no second hop
                return DownloadResult(
                    body: data,
                    contentType: httpResponse.value(forHTTPHeaderField: "Content-Type") ?? "",
                    contentLength: parseContentLength(httpResponse.value(forHTTPHeaderField: "Content-Length")),
                    filename: filenameFromURL(rawURL)
                )

            default:
                throw downloadError(data, httpResponse)
            }
        }
    }

    /// Resolves an API-routable download URL to the temporary storage address
    /// Basecamp redirects to, without fetching the file. Your own `URLSession`,
    /// a background one included, can then stream a file of any size to disk.
    ///
    /// ```swift
    /// let location = try await account.resolveDownloadURL(url)
    /// // `storage`: your URLSession, whose delegate follows no redirect.
    /// let (file, response) = try await storage.download(from: location.url)
    /// ```
    ///
    /// Shares ``downloadURL(_:)``'s authenticated first hop (origin rewriting,
    /// retries, hooks, the app's executor) and stops at its redirect. Never
    /// contacts storage. Fetch the address promptly: Basecamp decides when it
    /// expires, and it is not a permalink. Send it no Basecamp credential, and
    /// follow no redirect from it (SPEC §14 "Temporary Download URL Handoff").
    ///
    /// A server that answers with the file itself (a local Basecamp storing
    /// files on disk) has no such address, and throws
    /// ``BasecampError/usage(message:hint:)``: read that file with
    /// ``downloadURL(_:)``. An app's ``RequestExecutor`` must return the 3xx for
    /// the operation `ResolveDownloadURL`; following it fetches the whole file,
    /// and throws the same.
    ///
    /// - Parameter rawURL: Absolute download URL (e.g., from bc-attachment elements).
    /// - Returns: The ``DownloadLocation``.
    /// - Throws: ``BasecampError/usage(message:hint:)`` if rawURL is empty or not
    ///   absolute, or the answer was the file itself.
    public func resolveDownloadURL(_ rawURL: String) async throws -> DownloadLocation {
        try await withDownloadHop1("ResolveDownloadURL", rawURL) { data, httpResponse, rewrittenURL in
            switch httpResponse.statusCode {
            case 301, 302, 303, 307, 308:
                return DownloadLocation(
                    url: try storageAddress(httpResponse, rewrittenURL: rewrittenURL),
                    filename: filenameFromURL(rawURL))
            case 200..<300:
                throw BasecampError.usage(
                    message: "the answer was the file itself; no temporary download URL is available",
                    hint: "Use downloadURL to read the file instead. A RequestExecutor must return the redirect of ResolveDownloadURL, not follow it")
            default:
                throw downloadError(data, httpResponse)
            }
        }
    }

    // MARK: - Private Helpers

    /// The redirect's `Location` resolved against hop 1's URL, as an address
    /// safe to hand out (SPEC §14 "Temporary Download URL Handoff"): HTTP(S)
    /// without userinfo, never plain HTTP from an HTTPS API, and plain HTTP only
    /// on a development host. No failure renders any of it: a storage URL can
    /// carry a credential in its path as well as its query.
    private func storageAddress(_ response: HTTPURLResponse, rewrittenURL: String) throws -> URL {
        func refusal(_ message: String) -> BasecampError {
            .api(
                message: message, httpStatus: response.statusCode, hint: nil, requestId: nil,
                decodeFailure: nil, retryAfterSeconds: nil)
        }
        guard let location = response.value(forHTTPHeaderField: "Location"), !location.isEmpty,
              let base = URL(string: rewrittenURL),
              let address = URL(string: location, relativeTo: base)?.absoluteURL else {
            throw refusal("download redirect has no usable storage URL")
        }
        let isSecure = switch address.scheme?.lowercased() {
        case "https": true
        case "http":
            base.scheme?.lowercased() == "http" && permitsCleartext(
                address.absoluteString, developmentHosts: client.config.developmentHTTPHosts)
        default: false
        }
        guard isSecure, address.host?.isEmpty == false, address.user == nil, address.password == nil else {
            throw refusal("download redirect has no secure storage URL")
        }
        return address
    }

    private func downloadError(_ data: Data, _ response: HTTPURLResponse) -> BasecampError {
        BasecampError.fromHTTPResponse(
            status: response.statusCode, data: data,
            headers: response.allHeaderFields as? [String: String] ?? [:],
            requestId: response.value(forHTTPHeaderField: "X-Request-Id")
        )
    }

    /// Runs hop 1, the authenticated API request every download starts with, as
    /// `operation`, and `finish` on its answer and the URL it was sent to,
    /// between one pair of operation hooks.
    private func withDownloadHop1<Result: Sendable>(
        _ operation: String, _ rawURL: String,
        finish: (_ data: Data, _ response: HTTPURLResponse, _ rewrittenURL: String) async throws -> Result
    ) async throws -> Result {
        // Validation
        guard !rawURL.isEmpty else {
            throw BasecampError.usage(message: "download URL is required", hint: nil)
        }
        guard let parsed = URLComponents(string: rawURL),
              let scheme = parsed.scheme,
              scheme == "http" || scheme == "https",
              parsed.host?.isEmpty == false else {
            throw BasecampError.usage(message: "download URL must be an absolute URL", hint: nil)
        }

        // Operation hooks
        let op = OperationInfo(
            service: "Account",
            operation: operation,
            resourceType: "download",
            isMutation: false
        )
        let startTime = CFAbsoluteTimeGetCurrent()
        safeInvokeHooks { $0.onOperationStart(op) }

        do {
            // URL rewriting: replace origin with config.baseURL, preserve path+query+fragment
            guard var rewrittenComponents = URLComponents(string: client.config.baseURL) else {
                throw BasecampError.usage(message: "Invalid base URL", hint: nil)
            }
            rewrittenComponents.percentEncodedPath = parsed.percentEncodedPath
            rewrittenComponents.percentEncodedQuery = parsed.percentEncodedQuery
            rewrittenComponents.percentEncodedFragment = parsed.percentEncodedFragment

            guard let rewrittenURL = rewrittenComponents.string else {
                throw BasecampError.usage(message: "Failed to construct rewritten URL", hint: nil)
            }

            // Hop 1: Authenticated API request (capture redirect)
            // Through the client's executor, as the API request it is (SPEC
            // §13 "Downloads"): the default stack's hop-1 retry, or one
            // execute on the app's. If an app executor followed the redirect
            // itself, its final response is the file.
            let hop1 = try httpClient.makeRequest(
                op, method: "GET", url: rewrittenURL, idempotent: true,
                requestOptions: RequestOptions(), kind: .download)
            let (data, httpResponse) = try await httpClient.send(hop1)

            let result = try await finish(data, httpResponse, rewrittenURL)
            let durationMs = millisSince(startTime)
            safeInvokeHooks { $0.onOperationEnd(op, result: OperationResult(durationMs: durationMs)) }
            return result
        } catch {
            let durationMs = millisSince(startTime)
            safeInvokeHooks { $0.onOperationEnd(op, result: OperationResult(durationMs: durationMs, error: error)) }
            throw error
        }
    }

    private func safeInvokeHooks(_ invoke: (any BasecampHooks) -> Void) {
        invoke(hooks)
    }

    private func millisSince(_ startTime: CFAbsoluteTime) -> Int {
        Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
    }
}

/// Parse Content-Length header defensively, returning -1 for missing/invalid values.
private func parseContentLength(_ value: String?) -> Int64 {
    guard let value, !value.isEmpty else { return -1 }
    guard let parsed = Int64(value), parsed >= 0 else { return -1 }
    return parsed
}
