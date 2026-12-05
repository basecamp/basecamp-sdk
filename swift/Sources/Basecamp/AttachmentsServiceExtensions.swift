import Foundation
import BasecampCore
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

// Direct uploads (SPEC §18 "Attachment Uploads"): hand-written composition
// over the generated CreateDirectUpload and UploadDirectUpload, in the Swift
// same-module extension §18 rule 5 designates. It makes no wire request of
// its own, and hooks see the two operations under their own names (rule 3).
// The PUT is addressed by the sgid on this client's own base URL, never by
// the create's direct_upload.url, so Authorization never leaves the
// configured origin.

/// An uploaded file, ready to embed in rich text.
///
/// The sgid can go into a local draft at once, but content that embeds it
/// saves only after its upload has finished: Basecamp refuses rich text naming
/// an attachment whose file hasn't arrived (422).
public struct UploadedAttachment: Sendable, Equatable, Codable {
    /// What rich text embeds: ``richTextTag`` writes it into a tag for you.
    public let attachableSgid: String
    public let filename: String
    public let contentType: String
    public let byteSize: Int64
    /// Whether Basecamp can render a preview of it (from the create's answer).
    public let previewable: Bool?
    /// Polls the preview's progress (from the create's answer).
    public let previewStatusUrl: String?

    public init(
        attachableSgid: String, filename: String, contentType: String, byteSize: Int64,
        previewable: Bool? = nil, previewStatusUrl: String? = nil
    ) {
        self.attachableSgid = attachableSgid
        self.filename = filename
        self.contentType = contentType
        self.byteSize = byteSize
        self.previewable = previewable
        self.previewStatusUrl = previewStatusUrl
    }

    /// `<bc-attachment sgid="…"></bc-attachment>`, for any rich-text field.
    public var richTextTag: String { richTextTag(caption: nil) }

    /// `<bc-attachment sgid="…" caption="…"></bc-attachment>`; no caption
    /// attribute when `caption` is nil.
    public func richTextTag(caption: String?) -> String {
        let captionAttribute = caption.map { " caption=\"\(Self.escapeAttribute($0))\"" } ?? ""
        return "<bc-attachment sgid=\"\(Self.escapeAttribute(attachableSgid))\"\(captionAttribute)></bc-attachment>"
    }

    static func escapeAttribute(_ value: String) -> String {
        // By scalar, not Character: a quote followed by a combining mark is
        // one Character, and would slip past a Character match unescaped.
        var out = ""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            case "'": out += "&#39;"
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out
    }
}

/// A direct upload whose file hasn't been sent: the attachment exists, and
/// its PUT is for the app to send, now or from a background `URLSession`
/// (SPEC §13 "Prepared Requests").
///
/// It holds no credential and no bytes, so it can be stored as a task's
/// ``serialized()`` description and read back after a relaunch.
/// ``AttachmentsService/authorize(_:)`` builds the PUT with the client's
/// current credentials whenever it is needed.
///
/// ```swift
/// let upload = try await account.attachments.prepareUpload(file: url)
/// let task = session.uploadTask(with: try await account.attachments.authorize(upload), fromFile: upload.fileURL)
/// task.taskDescription = try upload.serialized()
/// task.resume()
/// // urlSession(_:task:didCompleteWithError:), after any relaunch, once error is nil:
/// let attachment = try PreparedUpload(serialized: task.taskDescription!).decode(response: task.response, body: received)
/// ```
public struct PreparedUpload: Sendable, Equatable, Codable {
    /// The serialized form's version.
    public static let formatVersion = 1

    public let formatVersion: Int
    /// The account client's base URL it was created through, origin and account.
    public let baseURL: String
    /// The file to send.
    public let fileURL: URL
    /// The attachment, as the create described it.
    public let attachment: UploadedAttachment

    init(baseURL: String, fileURL: URL, attachment: UploadedAttachment) {
        self.formatVersion = Self.formatVersion
        self.baseURL = baseURL
        self.fileURL = fileURL
        self.attachment = attachment
    }

    /// JSON for a task description or a store: account, origin, sgid, file,
    /// filename, content type and size. Never a credential or the bytes.
    public func serialized() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    /// Reads back what ``serialized()`` wrote.
    public init(serialized: String) throws {
        let decoded: PreparedUpload
        do {
            decoded = try JSONDecoder().decode(PreparedUpload.self, from: Data(serialized.utf8))
        } catch {
            throw BasecampError.usage(message: "Not a serialized PreparedUpload", hint: nil)
        }
        guard decoded.formatVersion == Self.formatVersion else {
            throw BasecampError.usage(
                message: "PreparedUpload format \(decoded.formatVersion) is not \(Self.formatVersion)",
                hint: "Prepare the upload again with this SDK version")
        }
        self = decoded
    }

    /// Decodes the answer the PUT got, as a `URLSessionTask` reports it: 204
    /// is the attachment; anything else the `BasecampError` SPEC §6 makes of
    /// it, with the direct-upload hints (SPEC §18 "Attachment Uploads"). A
    /// task that finished with an error has no answer; handle that first.
    public func decode(response: URLResponse?, body: Data?) throws -> UploadedAttachment {
        guard let response = response as? HTTPURLResponse else {
            throw BasecampError.usage(
                message: "The upload finished without an HTTP response",
                hint: "Check the task's error before decoding its response")
        }
        if let answered = response.url, let base = URL(string: baseURL),
           HTTPClient.urlOriginForDisplay(answered.absoluteString).lowercased()
            != HTTPClient.urlOriginForDisplay(base.absoluteString).lowercased() {
            // A background session follows redirects itself, so the answer can
            // come from another origin; its 2xx is not this upload's.
            throw BasecampError.api(
                message: "The upload was answered by \(HTTPClient.urlOriginForDisplay(answered.absoluteString)), not the account's origin",
                httpStatus: response.statusCode, hint: "Start a new upload", requestId: nil,
                decodeFailure: nil, retryAfterSeconds: nil)
        }
        if (300..<400).contains(response.statusCode), response.statusCode != 304 {
            // Never the body or the Location's path and query: a redirect can
            // carry a signed URL (SPEC §13).
            throw BaseService.redirectError(response, relativeTo: URL(string: baseURL))
        }
        guard (200..<300).contains(response.statusCode) else {
            throw AttachmentsService.hinted(
                BasecampError.fromHTTPResponse(
                    status: response.statusCode, data: body,
                    headers: response.allHeaderFields as? [String: String] ?? [:],
                    requestId: response.value(forHTTPHeaderField: "X-Request-Id")),
                AttachmentsService.putHints)
        }
        return attachment
    }

    /// Decodes an answer given as its parts.
    public func decode(status: Int, headers: [String: String], body: Data) throws -> UploadedAttachment {
        let url = URL(string: baseURL) ?? fileURL
        return try decode(
            response: HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers),
            body: body)
    }
}

extension AttachmentsService {
    /// The source of a one-call upload.
    public enum UploadSource: Sendable {
        /// Bytes in memory.
        case data(Data)
        /// A local file, streamed from disk as it is sent.
        case file(URL)
        /// A stream of a known length; `open` is called once per send and must
        /// return a fresh stream from the start, since a retry resends from byte zero.
        case stream(length: Int64, open: @Sendable () throws -> InputStream)
    }

    /// Uploads a file and returns the attachment, ready to embed with
    /// ``UploadedAttachment/richTextTag``: a direct upload's create, then its PUT
    /// (SPEC §18 "Attachment Uploads").
    ///
    /// - Parameters:
    ///   - file: A local file. Streamed, never read into memory.
    ///   - filename: Defaults to the file's name.
    ///   - contentType: Defaults to the type its extension names, else
    ///     `application/octet-stream` (Basecamp sniffs the type itself).
    ///   - progress: Bytes sent so far, and the total.
    public func upload(
        file: URL, filename: String? = nil, contentType: String? = nil,
        progress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil,
        requestOptions: RequestOptions = .init()
    ) async throws -> UploadedAttachment {
        try await upload(
            .file(file), filename: filename ?? file.lastPathComponent, contentType: contentType,
            progress: progress, requestOptions: requestOptions)
    }

    /// Uploads bytes (or a stream of known length) under `filename`. See
    /// ``upload(file:filename:contentType:progress:requestOptions:)``.
    public func upload(
        _ source: UploadSource, filename: String, contentType: String? = nil,
        progress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil,
        requestOptions: RequestOptions = .init()
    ) async throws -> UploadedAttachment {
        try Self.checkFilename(filename)
        let type = contentType.flatMap { $0.isEmpty ? nil : $0 } ?? Self.contentType(forFilename: filename)
        let reporter = progress.map(ProgressReporter.init)
        let body = try Self.requestBody(source, contentType: type, progress: reporter?.report)
        let size = try Self.length(of: body)
        let created = try await createUpload(
            filename: filename, contentType: type, byteSize: size, requestOptions: requestOptions)
        try await sendBody(body, for: created.attachableSgid, requestOptions: requestOptions)
        reporter?.finish(size)
        return created
    }

    /// Creates the direct upload for a local file and returns it unsent, for
    /// a background `URLSession` (see ``PreparedUpload``) or a later
    /// ``sendPreparedUpload(_:progress:requestOptions:)``. One request; no bytes sent.
    public func prepareUpload(
        file: URL, filename: String? = nil, contentType: String? = nil,
        requestOptions: RequestOptions = .init()
    ) async throws -> PreparedUpload {
        let name = filename ?? file.lastPathComponent
        try Self.checkFilename(name)
        // Refused before the create, not at authorize: a staged upload whose
        // PUT can never be prepared would be left unused.
        guard requestOptions.configure == nil else {
            throw BasecampError.usage(
                message: "A prepared request cannot take requestOptions.configure",
                hint: "Set headers on the URLRequest that authorize returns")
        }
        let type = contentType.flatMap { $0.isEmpty ? nil : $0 } ?? Self.contentType(forFilename: name)
        let body = RequestBody.file(file, contentType: type)
        let created = try await createUpload(
            filename: name, contentType: type, byteSize: try Self.length(of: body), requestOptions: requestOptions)
        return PreparedUpload(baseURL: Self.withoutUserInfo(accountClient.baseURL), fileURL: file, attachment: created)
    }

    /// The prepared upload's PUT, authorized with the client's credentials
    /// now: for `uploadTask(with:fromFile:)` with ``PreparedUpload/fileURL``.
    /// Call it again for fresh credentials after a relaunch or a 401.
    public func authorize(_ upload: PreparedUpload, requestOptions: RequestOptions = .init()) async throws -> URLRequest {
        try checkAccount(upload)
        try checkUnchanged(upload)
        return try await prepareUploadDirectUpload(
            attachableSgid: upload.attachment.attachableSgid,
            body: .file(upload.fileURL, contentType: upload.attachment.contentType),
            requestOptions: requestOptions
        ).urlRequest
    }

    /// Sends a prepared upload's file in this process. A PUT whose answer was
    /// lost can be sent again: Basecamp answers the same bytes with 204.
    public func sendPreparedUpload(
        _ upload: PreparedUpload,
        progress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil,
        requestOptions: RequestOptions = .init()
    ) async throws -> UploadedAttachment {
        try checkAccount(upload)
        try checkUnchanged(upload)
        let reporter = progress.map(ProgressReporter.init)
        try await sendBody(
            .file(upload.fileURL, contentType: upload.attachment.contentType, onProgress: reporter?.report),
            for: upload.attachment.attachableSgid, requestOptions: requestOptions)
        reporter?.finish(upload.attachment.byteSize)
        return upload.attachment
    }

    // MARK: - Internals

    static let createHints: [Int: String] = [
        507: "The account has reached its storage limit. Free up space or upgrade before uploading.",
    ]

    static let putHints: [Int: String] = [
        404: "This direct upload no longer exists: one unused for 30 days is deleted. Start a new upload.",
        403: "This direct upload already holds a different file, or you can't upload to it. Start a new upload.",
    ]

    private func createUpload(
        filename: String, contentType: String, byteSize: Int64, requestOptions: RequestOptions
    ) async throws -> UploadedAttachment {
        let created: CreateDirectUploadResponseContent
        do {
            created = try await createDirectUpload(
                req: CreateDirectUploadRequest(
                    blob: DirectUploadBlob(byteSize: Int(byteSize), contentType: contentType, filename: filename)),
                requestOptions: requestOptions)
        } catch {
            throw Self.hinted(error, Self.createHints)
        }
        guard !created.attachableSgid.isEmpty else {
            // An empty sgid would address the PUT to the route's bare prefix.
            throw BasecampError.api(
                message: "The direct upload's answer has no attachable_sgid",
                httpStatus: 200, hint: nil, requestId: nil, decodeFailure: nil, retryAfterSeconds: nil)
        }
        return UploadedAttachment(
            attachableSgid: created.attachableSgid,
            filename: created.filename ?? filename,
            contentType: created.contentType ?? contentType,
            byteSize: created.byteSize.map(Int64.init) ?? byteSize,
            previewable: created.previewable,
            previewStatusUrl: created.previewStatusUrl)
    }

    private func sendBody(_ body: RequestBody, for attachableSgid: String, requestOptions: RequestOptions) async throws {
        do {
            try await uploadDirectUpload(attachableSgid: attachableSgid, body: body, requestOptions: requestOptions)
        } catch {
            throw Self.hinted(error, Self.putHints)
        }
    }

    private func checkAccount(_ upload: PreparedUpload) throws {
        guard upload.baseURL == Self.withoutUserInfo(accountClient.baseURL) else {
            throw BasecampError.usage(
                message: "This upload was prepared for another account or origin",
                hint: "Use the account client that prepared it")
        }
    }

    /// The upload was created for the file's size then; a file that has
    /// changed since would be sent under the old size.
    private func checkUnchanged(_ upload: PreparedUpload) throws {
        let now = try Self.length(of: .file(upload.fileURL, contentType: upload.attachment.contentType))
        guard now == upload.attachment.byteSize else {
            throw BasecampError.usage(
                message: "The upload file is \(now) bytes, but the upload was prepared for \(upload.attachment.byteSize)",
                hint: "Prepare a new upload for the file as it is now")
        }
    }

    /// A base URL as a PreparedUpload stores it: no user or password, which a
    /// serialized upload must never carry.
    static func withoutUserInfo(_ url: String) -> String {
        guard var components = URLComponents(string: url), components.user != nil || components.password != nil
        else { return url }
        components.user = nil
        components.password = nil
        return components.string ?? url
    }

    /// The error with the hint the table names for its status, when it carries
    /// none of its own (SPEC §18 "Attachment Uploads").
    static func hinted(_ error: any Error, _ hints: [Int: String]) -> any Error {
        guard let error = error as? BasecampError,
              error.hint?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true
        else { return error }
        switch error {
        case .limitExceeded(let message, _, let requestId):
            return hints[507].map { BasecampError.limitExceeded(message: message, hint: $0, requestId: requestId) } ?? error
        case .notFound(let message, _, let requestId):
            return hints[404].map { BasecampError.notFound(message: message, hint: $0, requestId: requestId) } ?? error
        case .forbidden(let message, _, let requestId):
            return hints[403].map { BasecampError.forbidden(message: message, hint: $0, requestId: requestId) } ?? error
        default:
            return error
        }
    }

    static func requestBody(
        _ source: UploadSource, contentType: String,
        progress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)?
    ) throws -> RequestBody {
        switch source {
        case .data(let data):
            return .data(data, contentType: contentType, onProgress: progress)
        case .file(let url):
            return .file(url, contentType: contentType, onProgress: progress)
        case .stream(let length, let open):
            guard length >= 0 else {
                throw BasecampError.usage(message: "An upload stream's length must not be negative", hint: nil)
            }
            return .stream(contentType: contentType, length: length, onProgress: progress, open: open)
        }
    }

    static func checkFilename(_ filename: String) throws {
        guard !filename.isEmpty, filename != "/" else {
            throw BasecampError.usage(message: "An upload needs a filename", hint: nil)
        }
    }

    static func length(of body: RequestBody) throws -> Int64 {
        if case .file(let url) = body.source {
            var isDirectory: ObjCBool = false
            guard url.isFileURL, FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
                  !isDirectory.boolValue
            else {
                throw BasecampError.usage(message: "Not a file to upload: \(url.lastPathComponent)", hint: nil)
            }
        }
        guard let length = body.length else {
            if case .file(let url) = body.source {
                throw BasecampError.usage(message: "Cannot read the upload file's size: \(url.lastPathComponent)", hint: nil)
            }
            throw BasecampError.usage(message: "An upload needs its length before it is sent", hint: nil)
        }
        return length
    }

    /// The content type a filename's extension names, else
    /// `application/octet-stream`.
    static func contentType(forFilename filename: String) -> String {
        let ext = (filename as NSString).pathExtension.lowercased()
        #if canImport(UniformTypeIdentifiers)
        if !ext.isEmpty, let type = UTType(filenameExtension: ext)?.preferredMIMEType {
            return type
        }
        #endif
        return commonTypes[ext] ?? "application/octet-stream"
    }

    private static let commonTypes: [String: String] = [
        "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "gif": "image/gif",
        "webp": "image/webp", "heic": "image/heic", "svg": "image/svg+xml",
        "pdf": "application/pdf", "txt": "text/plain", "csv": "text/csv", "json": "application/json",
        "zip": "application/zip", "mp4": "video/mp4", "mov": "video/quicktime", "mp3": "audio/mpeg",
        "doc": "application/msword",
        "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "xls": "application/vnd.ms-excel",
        "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "ppt": "application/vnd.ms-powerpoint",
        "pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    ]
}

/// Passes a caller's progress through, and reports completion once the PUT
/// succeeds if the transport never did: an app's RequestExecutor need not
/// call the body's progress at all. A PUT retried after its last byte is not
/// reported twice, since completion is keyed off what was seen.
private final class ProgressReporter: @unchecked Sendable {
    private let callback: @Sendable (_ sent: Int64, _ total: Int64?) -> Void
    private let lock = NSLock()
    private var completed = false

    init(_ callback: @escaping @Sendable (_ sent: Int64, _ total: Int64?) -> Void) {
        self.callback = callback
    }

    var report: @Sendable (_ sent: Int64, _ total: Int64?) -> Void {
        { [self] sent, total in
            lock.lock()
            let repeated = completed && total == sent
            if total == sent { completed = true }
            lock.unlock()
            if !repeated { callback(sent, total) }
        }
    }

    func finish(_ size: Int64) {
        lock.lock()
        let done = completed
        completed = true
        lock.unlock()
        if !done { callback(size, size) }
    }
}
