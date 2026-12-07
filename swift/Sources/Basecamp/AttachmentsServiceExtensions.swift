import Foundation
import BasecampSDKCore
#if canImport(CryptoKit)
import CryptoKit
#endif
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
//
// Every PUT carries Content-MD5 (RFC 1864) of the bytes it sends. Once
// Basecamp has stored a file, it answers a PUT 204 only when that header names
// the stored file (403 otherwise), so with it the SDK's own retry of the PUT,
// and a resend after a lost answer, is safe. The digest is computed before the
// create, so a source that can't be read fails before anything is staged.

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
/// ``AttachmentsService/authorize(_:requestOptions:)`` builds the PUT with the
/// client's current credentials whenever it is needed, with the file's
/// `Content-MD5`, computed once when it was prepared.
///
/// A background session follows redirects without asking its delegate, so
/// decode its answer with ``decode(response:request:body:)``, which refuses
/// one that came from any URL but the PUT's. Install
/// `DirectUploadRedirects` in the delegate of a session that does ask.
///
/// ```swift
/// let upload = try await account.attachments.prepareUpload(file: url)
/// let task = session.uploadTask(with: try await account.attachments.authorize(upload), fromFile: upload.fileURL)
/// task.taskDescription = try upload.serialized()
/// task.resume()
/// // urlSession(_:task:didCompleteWithError:), after any relaunch, once error is nil:
/// let attachment = try PreparedUpload(serialized: task.taskDescription!)
///     .decode(response: task.response, request: task.originalRequest, body: received)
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
    /// The file's `Content-MD5` when it was prepared, which its PUT carries.
    /// Nil only in one serialized by an SDK from before the header;
    /// `authorize` and `sendPreparedUpload` then compute it from the file.
    public let contentMD5: String?

    init(baseURL: String, fileURL: URL, attachment: UploadedAttachment, contentMD5: String?) {
        self.formatVersion = Self.formatVersion
        self.baseURL = baseURL
        self.fileURL = fileURL
        self.attachment = attachment
        self.contentMD5 = contentMD5
    }

    /// JSON for a task description or a store: account, origin, sgid, file,
    /// filename, content type, size and `Content-MD5`. Never a credential or
    /// the bytes.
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

    /// Decodes the answer a `URLSessionTask` got for this upload's PUT,
    /// refusing one that came from any URL but the one the PUT was sent to:
    /// pass the task's `response` and `originalRequest`.
    ///
    /// A background session follows redirects itself, so its answer can come
    /// from wherever a 3xx pointed; that answer's 2xx is not this upload's,
    /// and it is an `api` error here, never success. This cannot stop the
    /// bytes being sent: only a delegate's `DirectUploadRedirects` can, in a
    /// session that asks it. Otherwise as ``decode(response:body:)``.
    public func decode(response: URLResponse?, request: URLRequest?, body: Data?) throws -> UploadedAttachment {
        guard let sent = request?.url else {
            throw BasecampError.usage(
                message: "The upload's request is needed to check where its answer came from",
                hint: "Pass the task's originalRequest")
        }
        if let answered = (response as? HTTPURLResponse)?.url, !isSameResource(answered, sent) {
            throw BasecampError.api(
                message: "The upload was answered at another URL, on \(HTTPClient.urlOriginForDisplay(answered.absoluteString)), not the one it was sent to",
                httpStatus: (response as? HTTPURLResponse)?.statusCode ?? 0, hint: "Start a new upload", requestId: nil,
                decodeFailure: nil, retryAfterSeconds: nil)
        }
        return try decode(response: response, body: body)
    }

    /// Decodes the answer the PUT got, as a `URLSessionTask` reports it: 204
    /// is the attachment; anything else the `BasecampError` SPEC §6 makes of
    /// it, with the direct-upload hints (SPEC §18 "Attachment Uploads"). A
    /// task that finished with an error has no answer; handle that first.
    ///
    /// It refuses an answer from another origin, but cannot tell another path
    /// on the account's origin from the PUT's; prefer
    /// ``decode(response:request:body:)``, which can.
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
        /// A stream of a known length. `open` is called once to compute the
        /// PUT's `Content-MD5` before anything is sent, then once per send, and
        /// must return a fresh stream from the start each time with the same
        /// bytes: a retry resends from byte zero.
        case stream(length: Int64, open: @Sendable () throws -> InputStream)
    }

    /// Uploads a file and returns the attachment, ready to embed with
    /// ``UploadedAttachment/richTextTag``: a direct upload's create, then its PUT
    /// (SPEC §18 "Attachment Uploads").
    ///
    /// The PUT carries the bytes' `Content-MD5`, which makes resending it safe:
    /// the SDK's own retry, or yours after an answer was lost. The file is read
    /// once for it before the create (without progress reports), then again as
    /// it is sent. Every source here can be read twice, so every PUT carries
    /// it; a caller's own `Content-MD5` in `requestOptions.headers` is
    /// replaced, on the PUT only. A caller of the generated `uploadDirectUpload`
    /// sends `Content-MD5` itself, in its `requestOptions.headers`.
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
        let digest = try Self.contentMD5(of: body)
        let created = try await createUpload(
            filename: filename, contentType: type, byteSize: size, requestOptions: requestOptions)
        try await sendBody(
            body, for: created.attachableSgid, requestOptions: Self.withContentMD5(requestOptions, digest))
        reporter?.finish(size)
        return created
    }

    /// Creates the direct upload for a local file and returns it unsent, for
    /// a background `URLSession` (see ``PreparedUpload``) or a later
    /// ``sendPreparedUpload(_:progress:requestOptions:)``. One request; no bytes
    /// sent. The file is read once first, for its `Content-MD5`.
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
        let size = try Self.length(of: body)
        let digest = try Self.contentMD5(of: body)
        let created = try await createUpload(
            filename: name, contentType: type, byteSize: size, requestOptions: requestOptions)
        return PreparedUpload(
            baseURL: Self.withoutUserInfo(accountClient.baseURL), fileURL: file, attachment: created, contentMD5: digest)
    }

    /// The prepared upload's PUT, authorized with the client's credentials
    /// now: for `uploadTask(with:fromFile:)` with ``PreparedUpload/fileURL``.
    /// It carries the ``PreparedUpload/contentMD5`` computed when the upload
    /// was prepared, or, for one serialized before the header, computed now
    /// from the file: without it a resend of a stored file is refused (403).
    /// Call it again for fresh credentials after a relaunch or a 401.
    public func authorize(_ upload: PreparedUpload, requestOptions: RequestOptions = .init()) async throws -> URLRequest {
        try checkAccount(upload)
        try checkUnchanged(upload)
        let body = RequestBody.file(upload.fileURL, contentType: upload.attachment.contentType)
        let digest = try upload.contentMD5 ?? Self.contentMD5(of: body)
        return try await prepareUploadDirectUpload(
            attachableSgid: upload.attachment.attachableSgid, body: body,
            requestOptions: Self.withContentMD5(requestOptions, digest)
        ).urlRequest
    }

    /// Sends a prepared upload's file in this process, with its `Content-MD5`
    /// (computed now for an upload serialized before the header). A PUT whose
    /// answer was lost can be sent again: Basecamp answers the same file with 204.
    public func sendPreparedUpload(
        _ upload: PreparedUpload,
        progress: (@Sendable (_ sent: Int64, _ total: Int64?) -> Void)? = nil,
        requestOptions: RequestOptions = .init()
    ) async throws -> UploadedAttachment {
        try checkAccount(upload)
        try checkUnchanged(upload)
        let digest = try upload.contentMD5
            ?? Self.contentMD5(of: .file(upload.fileURL, contentType: upload.attachment.contentType))
        let reporter = progress.map(ProgressReporter.init)
        try await sendBody(
            .file(upload.fileURL, contentType: upload.attachment.contentType, onProgress: reporter?.report),
            for: upload.attachment.attachableSgid, requestOptions: Self.withContentMD5(requestOptions, digest))
        reporter?.finish(upload.attachment.byteSize)
        return upload.attachment
    }

    // MARK: - Internals

    static let createHints: [Int: String] = [
        507: "The account has reached its storage limit. Free up space or upgrade before uploading.",
    ]

    static let putHints: [Int: String] = [
        404: "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload.",
        403: "This direct upload already holds a file, or you can't upload to it. Start a new upload.",
    ]

    /// A copy of the caller's options for the PUT alone, carrying `digest` as
    /// `Content-MD5` in place of any header of that name the caller set, in
    /// any ASCII case. The caller's own value is never sent: it may name other
    /// bytes, and a PUT whose Content-MD5 is wrong is refused.
    static func withContentMD5(_ options: RequestOptions, _ digest: String) -> RequestOptions {
        var copy = options
        copy.headers = options.headers.filter { !isContentMD5Header($0.key) }
        copy.headers["Content-MD5"] = digest
        return copy
    }

    static func isContentMD5Header(_ name: String) -> Bool {
        // ASCII folding only: lowercased() would fold a non-ASCII name (the
        // Kelvin sign) onto this one. Spelled out with explicit types, since
        // the one-expression form outran CI's type checker.
        let target: [UInt8] = Array("content-md5".utf8)
        let bytes: [UInt8] = Array(name.utf8)
        guard bytes.count == target.count else { return false }
        for index in 0..<bytes.count {
            let byte: UInt8 = bytes[index]
            let folded: UInt8 = (byte >= 0x41 && byte <= 0x5A) ? byte | 0x20 : byte
            if folded != target[index] { return false }
        }
        return true
    }

    /// The body's `Content-MD5`: the base64 of the MD5 of its bytes (RFC
    /// 1864), read in chunks, never whole. A file or stream that reads short
    /// of, or past, the length the create will declare is refused: the PUT
    /// would not send the bytes the digest names.
    static func contentMD5(of body: RequestBody) throws -> String {
        var hasher = ContentMD5()
        switch body.source {
        case .data(let data):
            hasher.update(data)
        case .file(let url):
            guard let stream = InputStream(url: url) else {
                throw BasecampError.usage(message: "Cannot read the upload file: \(url.lastPathComponent)", hint: nil)
            }
            let read = try hash(stream, into: &hasher, what: "the upload file \(url.lastPathComponent)")
            try checkLength(read, body.length, what: "The upload file \(url.lastPathComponent)")
        case .stream(let open):
            let read = try hash(try open(), into: &hasher, what: "the upload stream")
            try checkLength(read, body.length, what: "The upload stream")
        }
        return hasher.finalize()
    }

    private static func hash(_ stream: InputStream, into hasher: inout ContentMD5, what: String) throws -> Int64 {
        stream.open()
        defer { stream.close() }
        var buffer = [UInt8](repeating: 0, count: 64 * 1024)
        var total: Int64 = 0
        while true {
            // A large file stays cancellable while it is read.
            try Task.checkCancellation()
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count < 0 {
                // An error, not the end: a prefix's digest would name other bytes.
                throw BasecampError.usage(
                    message: "Cannot read \(what): \(stream.streamError?.localizedDescription ?? "read failed")", hint: nil)
            }
            if count == 0 { return total }
            buffer.withUnsafeBytes { hasher.update(UnsafeRawBufferPointer(rebasing: $0[0..<count])) }
            total += Int64(count)
        }
    }

    private static func checkLength(_ read: Int64, _ length: Int64?, what: String) throws {
        guard let length, read != length else { return }
        throw BasecampError.usage(
            message: "\(what) gave \(read) bytes, not the \(length) it is uploaded as", hint: nil)
    }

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

/// `Content-MD5` (RFC 1864): the base64 of a body's MD5, fed in pieces.
/// CryptoKit's MD5 where the platform has it; `MD5` below elsewhere (Linux).
struct ContentMD5 {
    #if canImport(CryptoKit)
    private var platform: Insecure.MD5?
    #endif
    private var fallback: MD5?

    /// `usePlatform: false` takes the RFC 1321 fallback even where CryptoKit
    /// exists, so tests run both on Apple platforms.
    init(usePlatform: Bool = true) {
        #if canImport(CryptoKit)
        if usePlatform {
            platform = Insecure.MD5()
            return
        }
        #endif
        fallback = MD5()
    }

    mutating func update(_ bytes: UnsafeRawBufferPointer) {
        #if canImport(CryptoKit)
        platform?.update(bufferPointer: bytes)
        #endif
        fallback?.update(bytes)
    }

    mutating func update(_ data: Data) {
        data.withUnsafeBytes { update($0) }
    }

    /// The base64 of the 16-byte digest, with padding.
    func finalize() -> String {
        #if canImport(CryptoKit)
        if let platform {
            return Data(platform.finalize()).base64EncodedString()
        }
        #endif
        return Data((fallback ?? MD5()).finalize()).base64EncodedString()
    }
}

/// MD5 (RFC 1321), incremental, with a 64-bit length. Compiled on every
/// platform, though only Linux sends with it, so its tests run everywhere.
struct MD5 {
    private var state: (UInt32, UInt32, UInt32, UInt32) = (0x6745_2301, 0xefcd_ab89, 0x98ba_dcfe, 0x1032_5476)
    private var block = [UInt8](repeating: 0, count: 64)
    private var blockCount = 0
    private var byteCount: UInt64 = 0

    mutating func update(_ bytes: UnsafeRawBufferPointer) {
        guard !bytes.isEmpty else { return }
        byteCount &+= UInt64(bytes.count)
        var index = 0
        if blockCount > 0 {
            let take = Swift.min(64 - blockCount, bytes.count)
            for offset in 0..<take { block[blockCount + offset] = bytes[offset] }
            blockCount += take
            index = take
            if blockCount < 64 { return }
            var current = state
            block.withUnsafeBytes { Self.compress(&current, $0, 0) }
            state = current
            blockCount = 0
        }
        // Whole blocks straight from the input, without copying them.
        var current = state
        while bytes.count - index >= 64 {
            Self.compress(&current, bytes, index)
            index += 64
        }
        state = current
        for offset in index..<bytes.count { block[offset - index] = bytes[offset] }
        blockCount = bytes.count - index
    }

    /// The 16-byte digest. Pads a copy, so the state it was called on is unchanged.
    func finalize() -> [UInt8] {
        var copy = self
        let bitLength = byteCount &* 8
        var padding: [UInt8] = [0x80]
        let afterMarker = (blockCount + 1) % 64
        padding += [UInt8](repeating: 0, count: (56 - afterMarker + 64) % 64)
        for shift in stride(from: 0, to: 64, by: 8) { padding.append(UInt8(truncatingIfNeeded: bitLength >> UInt64(shift))) }
        padding.withUnsafeBytes { copy.update($0) }
        var out: [UInt8] = []
        for word in [copy.state.0, copy.state.1, copy.state.2, copy.state.3] {
            for shift in stride(from: 0, to: 32, by: 8) { out.append(UInt8(truncatingIfNeeded: word >> UInt32(shift))) }
        }
        return out
    }

    private static let shifts: [UInt32] = [
        7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
        5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
        4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
        6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
    ]

    /// floor(abs(sin(i + 1)) * 2^32), RFC 1321's table T.
    private static let sines: [UInt32] = [
        0xd76a_a478, 0xe8c7_b756, 0x2420_70db, 0xc1bd_ceee, 0xf57c_0faf, 0x4787_c62a, 0xa830_4613, 0xfd46_9501,
        0x6980_98d8, 0x8b44_f7af, 0xffff_5bb1, 0x895c_d7be, 0x6b90_1122, 0xfd98_7193, 0xa679_438e, 0x49b4_0821,
        0xf61e_2562, 0xc040_b340, 0x265e_5a51, 0xe9b6_c7aa, 0xd62f_105d, 0x0244_1453, 0xd8a1_e681, 0xe7d3_fbc8,
        0x21e1_cde6, 0xc337_07d6, 0xf4d5_0d87, 0x455a_14ed, 0xa9e3_e905, 0xfcef_a3f8, 0x676f_02d9, 0x8d2a_4c8a,
        0xfffa_3942, 0x8771_f681, 0x6d9d_6122, 0xfde5_380c, 0xa4be_ea44, 0x4bde_cfa9, 0xf6bb_4b60, 0xbebf_bc70,
        0x289b_7ec6, 0xeaa1_27fa, 0xd4ef_3085, 0x0488_1d05, 0xd9d4_d039, 0xe6db_99e5, 0x1fa2_7cf8, 0xc4ac_5665,
        0xf429_2244, 0x432a_ff97, 0xab94_23a7, 0xfc93_a039, 0x655b_59c3, 0x8f0c_cc92, 0xffef_f47d, 0x8584_5dd1,
        0x6fa8_7e4f, 0xfe2c_e6e0, 0xa301_4314, 0x4e08_11a1, 0xf753_7e82, 0xbd3a_f235, 0x2ad7_d2bb, 0xeb86_d391,
    ]

    private static func compress(
        _ state: inout (UInt32, UInt32, UInt32, UInt32), _ bytes: UnsafeRawBufferPointer, _ offset: Int
    ) {
        var words = [UInt32](repeating: 0, count: 16)
        for i in 0..<16 {
            words[i] = UInt32(littleEndian: bytes.loadUnaligned(fromByteOffset: offset + i * 4, as: UInt32.self))
        }
        var (a, b, c, d) = state
        for i in 0..<64 {
            var f: UInt32
            let g: Int
            switch i {
            case 0..<16:
                f = (b & c) | (~b & d)
                g = i
            case 16..<32:
                f = (d & b) | (~d & c)
                g = (5 &* i &+ 1) % 16
            case 32..<48:
                f = b ^ c ^ d
                g = (3 &* i &+ 5) % 16
            default:
                f = c ^ (b | ~d)
                g = (7 &* i) % 16
            }
            f = f &+ a &+ sines[i] &+ words[g]
            a = d
            d = c
            c = b
            b = b &+ ((f &<< shifts[i]) | (f &>> (32 &- shifts[i])))
        }
        state = (state.0 &+ a, state.1 &+ b, state.2 &+ c, state.3 &+ d)
    }
}
