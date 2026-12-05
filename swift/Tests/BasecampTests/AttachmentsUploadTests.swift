import XCTest
@testable import Basecamp
@testable import BasecampAttachments

/// Direct uploads (SPEC §18 "Attachment Uploads"; §13 "Prepared Requests"):
/// the one-call composite, the prepared rung a background URLSession sends,
/// and the decoder that reads its answer back after a relaunch.
final class AttachmentsUploadTests: XCTestCase {
    private let sgid = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMTA0NjYyODUxMw--f4fec6f98ff48e45ceb144416a3a68234452a864"

    private func createJSON(url: String? = nil, contentType: String = "image/png", byteSize: Int = 12) -> Data {
        let target = url ?? "https://3.basecampapi.com/999999999/attachments/direct_uploads/\(sgid)"
        return Data("""
        {"id": 1046628513, "attachable_sgid": "\(sgid)", "filename": "logo.png", "content_type": "\(contentType)",
         "byte_size": \(byteSize), "previewable": true, "preview_status_url": "https://3.basecampapi.com/999999999/attachments/\(sgid).json",
         "direct_upload": {"url": "\(target)", "headers": {"Content-type": "\(contentType)"}}}
        """.utf8)
    }

    /// Answers the create with `create`, then the PUT with `putStatus`.
    private func transport(create: Data? = nil, createStatus: Int = 200, putStatus: Int = 204, putBody: Data = Data()) -> MockTransport {
        let createBody = create ?? createJSON()
        return MockTransport { request in
            let isCreate = request.httpMethod == "POST"
            let status = isCreate ? createStatus : putStatus
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json"])!
            return (isCreate ? createBody : putBody, response)
        }
    }

    private func bodyBytes(_ request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var out = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while case let n = stream.read(&buffer, maxLength: buffer.count), n > 0 { out.append(buffer, count: n) }
        return out
    }

    private func tempFile(_ name: String, _ contents: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name)
        try Data(contents.utf8).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return url
    }

    // MARK: - The one-call upload

    func testUploadCreatesThenPutsTheBytesToTheSgidRoute() async throws {
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)

        let attachment = try await account.attachments.upload(
            .data(Data("hello upload".utf8)), filename: "logo.png", contentType: "image/png")

        XCTAssertEqual(mock.requests.count, 2)
        let create = mock.requests[0].request
        XCTAssertEqual(create.httpMethod, "POST")
        XCTAssertEqual(create.url?.path, "/999999999/attachments/direct_uploads.json")
        let blob = try XCTUnwrap(
            (JSONSerialization.jsonObject(with: try XCTUnwrap(create.httpBody)) as? [String: Any])?["blob"] as? [String: Any])
        XCTAssertEqual(blob["filename"] as? String, "logo.png")
        XCTAssertEqual(blob["byte_size"] as? Int, 12)
        XCTAssertEqual(blob["content_type"] as? String, "image/png")

        let put = mock.requests[1].request
        XCTAssertEqual(put.httpMethod, "PUT")
        XCTAssertEqual(put.url?.path, "/999999999/attachments/direct_uploads/\(sgid)")
        XCTAssertEqual(put.value(forHTTPHeaderField: "Content-Type"), "image/png")
        XCTAssertEqual(bodyBytes(put), Data("hello upload".utf8))

        XCTAssertEqual(attachment, UploadedAttachment(
            attachableSgid: sgid, filename: "logo.png", contentType: "image/png", byteSize: 12,
            previewable: true, previewStatusUrl: "https://3.basecampapi.com/999999999/attachments/\(sgid).json"))
        XCTAssertEqual(attachment.richTextTag, "<bc-attachment sgid=\"\(sgid)\"></bc-attachment>")
    }

    func testUploadNeverSendsTheBytesToDirectUploadURL() async throws {
        let mock = transport(create: createJSON(url: "https://uploads.example.net/elsewhere/\(sgid)"))
        let account = makeTestAccountClient(transport: mock)

        _ = try await account.attachments.upload(.data(Data("hello upload".utf8)), filename: "logo.png")

        let put = mock.requests[1].request
        XCTAssertEqual(put.url?.host, "3.basecampapi.com")
        XCTAssertEqual(put.url?.path, "/999999999/attachments/direct_uploads/\(sgid)")
    }

    func testUploadFileStreamsFromDiskWithInferredNameTypeAndProgress() async throws {
        let file = try tempFile("report.png", "png bytes!")
        let mock = transport(create: createJSON(byteSize: 10))
        let account = makeTestAccountClient(transport: mock)
        let progress = ProgressLog()

        _ = try await account.attachments.upload(file: file, progress: { sent, total in progress.record(sent, total) })

        let blob = try XCTUnwrap(
            (JSONSerialization.jsonObject(with: try XCTUnwrap(mock.requests[0].request.httpBody)) as? [String: Any])?["blob"]
                as? [String: Any])
        XCTAssertEqual(blob["filename"] as? String, "report.png")
        XCTAssertEqual(blob["byte_size"] as? Int, 10)
        XCTAssertEqual(blob["content_type"] as? String, "image/png")
        let put = mock.requests[1].request
        XCTAssertNil(put.httpBody, "a file upload must stream, not be read into memory")
        XCTAssertNotNil(put.httpBodyStream)
        XCTAssertEqual(bodyBytes(put), Data("png bytes!".utf8))
        XCTAssertEqual(progress.last?.sent, 10)
        XCTAssertEqual(progress.last?.total, 10)
    }

    func testUnknownExtensionUploadsAsOctetStream() {
        XCTAssertEqual(AttachmentsService.contentType(forFilename: "notes.zzqq"), "application/octet-stream")
        XCTAssertEqual(AttachmentsService.contentType(forFilename: "noextension"), "application/octet-stream")
        XCTAssertEqual(AttachmentsService.contentType(forFilename: "Photo.JPG"), "image/jpeg")
    }

    func testFullAccountIsLimitExceededWithItsHintAndNoPut() async throws {
        let mock = transport(create: Data("{}".utf8), createStatus: 507)
        let account = makeTestAccountClient(transport: mock)

        do {
            _ = try await account.attachments.upload(.data(Data("x".utf8)), filename: "a.txt")
            XCTFail("Expected limit_exceeded")
        } catch let error as BasecampError {
            guard case .limitExceeded = error else { return XCTFail("Expected .limitExceeded, got \(error)") }
            XCTAssertEqual(error.hint, "The account has reached its storage limit. Free up space or upgrade before uploading.")
        }
        XCTAssertEqual(mock.requests.count, 1)
    }

    func testDeletedUploadIsNotFoundWithItsHint() async throws {
        let account = makeTestAccountClient(transport: transport(putStatus: 404, putBody: Data("{}".utf8)))
        do {
            _ = try await account.attachments.upload(.data(Data("x".utf8)), filename: "a.txt")
            XCTFail("Expected not_found")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
            XCTAssertEqual(error.hint, "This direct upload no longer exists: one unused for 30 days is deleted. Start a new upload.")
        }
    }

    func testRefusedPutIsForbiddenWithItsHint() async throws {
        let account = makeTestAccountClient(transport: transport(putStatus: 403))
        do {
            _ = try await account.attachments.upload(.data(Data("x".utf8)), filename: "a.txt")
            XCTFail("Expected forbidden")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
            XCTAssertEqual(
                error.hint, "This direct upload already holds a different file, or you can't upload to it. Start a new upload.")
        }
    }

    func testServerHintIsKept() {
        let error = AttachmentsService.hinted(
            BasecampError.forbidden(message: "no", hint: "the server's own", requestId: nil), AttachmentsService.putHints)
        XCTAssertEqual((error as? BasecampError)?.hint, "the server's own")
    }

    func testNegativeStreamLengthIsRefusedBeforeAnyRequest() async throws {
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        do {
            _ = try await account.attachments.upload(
                .stream(length: -1, open: { InputStream(data: Data()) }), filename: "a.bin")
            XCTFail("Expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
        }
        XCTAssertEqual(mock.requests.count, 0)
    }

    func testRichTextTagEscapesSgidAndCaption() {
        let attachment = UploadedAttachment(
            attachableSgid: "a\"b<c>&'", filename: "f", contentType: "text/plain", byteSize: 1)
        XCTAssertEqual(
            attachment.richTextTag(caption: "Q3 \"plan\" & <notes> 'draft'"),
            "<bc-attachment sgid=\"a&quot;b&lt;c&gt;&amp;&#39;\" caption=\"Q3 &quot;plan&quot; &amp; &lt;notes&gt; &#39;draft&#39;\"></bc-attachment>")
        XCTAssertEqual(attachment.richTextTag(caption: nil), attachment.richTextTag)
    }

    // MARK: - The prepared rung: a background URLSession upload

    /// Stands in for a background URLSession: it takes the request and the
    /// file when the app hands them over, and answers only later, as the
    /// session delegate would after a relaunch.
    private final class FakeBackgroundSession: @unchecked Sendable {
        private(set) var request: URLRequest?
        private(set) var file: URL?
        var taskDescription: String?

        func uploadTask(with request: URLRequest, fromFile file: URL) {
            self.request = request
            self.file = file
        }

        func complete(status: Int, body: Data = Data()) -> (URLResponse?, Data) {
            (HTTPURLResponse(url: request!.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: [:]), body)
        }
    }

    func testPreparedUploadCompletesLaterThroughABackgroundSession() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        let session = FakeBackgroundSession()

        let upload = try await account.attachments.prepareUpload(file: file)
        XCTAssertEqual(mock.requests.count, 1, "prepare sends the create and no bytes")

        session.uploadTask(with: try await account.attachments.authorize(upload), fromFile: upload.fileURL)
        session.taskDescription = try upload.serialized()
        XCTAssertEqual(mock.requests.count, 1, "authorize builds the PUT without sending it")

        let request = try XCTUnwrap(session.request)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.absoluteString, "https://3.basecampapi.com/999999999/attachments/direct_uploads/\(sgid)")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "image/png")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Length"), "12")
        XCTAssertTrue(request.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Bearer ") ?? false)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(session.file, file)

        // The stored description carries no credential and no bytes.
        let stored = try XCTUnwrap(session.taskDescription)
        let token = try XCTUnwrap(request.value(forHTTPHeaderField: "Authorization")).dropFirst("Bearer ".count)
        XCTAssertFalse(stored.contains(String(token)))
        XCTAssertFalse(stored.contains("Authorization"))
        XCTAssertFalse(stored.contains("hello upload"))

        // After a relaunch: read it back and decode the session's answer.
        let restored = try PreparedUpload(serialized: stored)
        XCTAssertEqual(restored, upload)
        let (response, body) = session.complete(status: 204)
        let attachment = try restored.decode(response: response, body: body)
        XCTAssertEqual(attachment.attachableSgid, sgid)
        XCTAssertEqual(attachment.byteSize, 12)
    }

    func testPreparedUploadDecodesFailuresToTheirErrors() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let account = makeTestAccountClient(transport: transport())
        let upload = try await account.attachments.prepareUpload(file: file)

        XCTAssertThrowsError(try upload.decode(status: 404, headers: [:], body: Data("{}".utf8))) { error in
            guard case .notFound(_, let hint, _) = error as? BasecampError else { return XCTFail("\(error)") }
            XCTAssertEqual(hint, "This direct upload no longer exists: one unused for 30 days is deleted. Start a new upload.")
        }
        XCTAssertThrowsError(try upload.decode(status: 401, headers: [:], body: Data())) { error in
            guard case .auth = error as? BasecampError else { return XCTFail("\(error)") }
        }
        XCTAssertThrowsError(try upload.decode(response: nil, body: nil)) { error in
            guard case .usage = error as? BasecampError else { return XCTFail("\(error)") }
        }
    }

    func testSendPreparedUploadSendsTheFileInProcess() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        let upload = try await account.attachments.prepareUpload(file: file)

        let attachment = try await account.attachments.sendPreparedUpload(upload)

        XCTAssertEqual(attachment.attachableSgid, sgid)
        XCTAssertEqual(mock.requests.count, 2)
        XCTAssertEqual(bodyBytes(mock.requests[1].request), Data("hello upload".utf8))
    }

    func testAPreparedUploadIsRefusedByAnotherAccount() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let mock = transport()
        let upload = try await makeTestAccountClient(transport: mock).attachments.prepareUpload(file: file)
        let other = makeTestAccountClient(transport: mock, accountId: "111")

        do {
            _ = try await other.attachments.authorize(upload)
            XCTFail("Expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
        }
    }

    func testASerializedUploadOfAnotherFormatIsRefused() {
        XCTAssertThrowsError(try PreparedUpload(serialized: "not json"))
        XCTAssertThrowsError(try PreparedUpload(serialized: #"{"formatVersion": 99, "baseURL": "x", "fileURL": "file:///x", "attachment": {"attachableSgid": "s", "filename": "f", "contentType": "t", "byteSize": 1}}"#))
    }

    func testAQuoteWithACombiningMarkIsStillEscaped() {
        let attachment = UploadedAttachment(attachableSgid: "s", filename: "f", contentType: "t", byteSize: 1)
        let tag = attachment.richTextTag(caption: "a\"\u{0301} onmouseover=x")
        XCTAssertFalse(tag.contains("\"\u{0301}"), tag)
        XCTAssertTrue(tag.hasPrefix("<bc-attachment sgid=\"s\" caption=\"a&quot;\u{0301} onmouseover=x\">"), tag)
    }

    func testARedirectAnswerNamesOnlyTheLocationOrigin() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let upload = try await makeTestAccountClient(transport: transport()).attachments.prepareUpload(file: file)

        XCTAssertThrowsError(try upload.decode(
            status: 302, headers: ["Location": "https://cdn.example.net/secret/path?sig=abc"],
            body: Data(#"{"error": "secret-body"}"#.utf8))) { error in
            let message = (error as? BasecampError)?.message ?? ""
            XCTAssertTrue(message.contains("https://cdn.example.net"), message)
            XCTAssertFalse(message.contains("sig=abc"), message)
            XCTAssertFalse(message.contains("secret"), message)
        }
    }

    func testAStoredBaseURLCarriesNoUserInfo() {
        XCTAssertEqual(
            AttachmentsService.withoutUserInfo("https://user:pw@3.basecampapi.com/999"),
            "https://3.basecampapi.com/999")
        XCTAssertEqual(AttachmentsService.withoutUserInfo("https://3.basecampapi.com/999"), "https://3.basecampapi.com/999")
    }

    func testAFileChangedSincePreparingIsRefused() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        let upload = try await account.attachments.prepareUpload(file: file)
        try Data("hello upload, edited".utf8).write(to: file)

        for attempt in [
            { _ = try await account.attachments.authorize(upload) },
            { _ = try await account.attachments.sendPreparedUpload(upload) },
        ] as [() async throws -> Void] {
            do {
                try await attempt()
                XCTFail("Expected usage")
            } catch let error as BasecampError {
                guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
            }
        }
        XCTAssertEqual(mock.requests.count, 1, "only the create")
    }

    func testPreparedRequestsRefuseConfigure() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let account = makeTestAccountClient(transport: transport())
        do {
            _ = try await account.attachments.prepareUploadDirectUpload(
                attachableSgid: sgid, body: .file(file, contentType: "image/png"),
                requestOptions: RequestOptions(configure: { $0.setValue("v", forHTTPHeaderField: "X-From-Configure") }))
            XCTFail("Expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
        }
    }

    func testADirectoryOrAnEmptyFilenameIsRefusedBeforeAnyRequest() async throws {
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        let dir = try tempFile("x.txt", "x").deletingLastPathComponent()
        for attempt in [
            { _ = try await account.attachments.upload(file: dir, filename: "dir.png") },
            { _ = try await account.attachments.upload(.data(Data("x".utf8)), filename: "") },
            { _ = try await account.attachments.prepareUpload(file: dir, filename: "dir.png") },
        ] as [() async throws -> Void] {
            do {
                try await attempt()
                XCTFail("Expected usage")
            } catch let error as BasecampError {
                guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
            }
        }
        XCTAssertEqual(mock.requests.count, 0)
    }

    func testRequestOptionsReachBothRequests() async throws {
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        _ = try await account.attachments.upload(
            .data(Data("hello upload".utf8)), filename: "logo.png",
            requestOptions: RequestOptions(headers: ["X-Trace": "t1"]))
        XCTAssertEqual(mock.requests.count, 2)
        for recorded in mock.requests {
            XCTAssertEqual(recorded.request.value(forHTTPHeaderField: "X-Trace"), "t1")
        }
    }

    func testAnAnswerFromAnotherOriginIsNotSuccess() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let upload = try await makeTestAccountClient(transport: transport()).attachments.prepareUpload(file: file)
        let foreign = HTTPURLResponse(
            url: URL(string: "https://elsewhere.example.net/landing")!, statusCode: 204,
            httpVersion: "HTTP/1.1", headerFields: [:])
        XCTAssertThrowsError(try upload.decode(response: foreign, body: nil)) { error in
            guard case .api = error as? BasecampError else { return XCTFail("Expected .api, got \(error)") }
        }
    }

    func testAPreparedRequestCarriesTheConfiguredTimeout() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let account = makeTestAccountClient(transport: transport())
        let prepared = try await account.attachments.prepareUploadDirectUpload(
            attachableSgid: sgid, body: .file(file, contentType: "image/png"))
        XCTAssertEqual(prepared.urlRequest.timeoutInterval, BasecampConfig().timeoutInterval)
        XCTAssertNotEqual(BasecampConfig().timeoutInterval, URLRequest(url: file).timeoutInterval,
                          "the test needs a configured timeout unlike Foundation's default")
    }

    func testAnEmptyContentTypeFallsBackToTheExtension() async throws {
        let mock = transport()
        _ = try await makeTestAccountClient(transport: mock).attachments.upload(
            .data(Data("hello upload".utf8)), filename: "logo.png", contentType: "")
        XCTAssertEqual(mock.requests.last?.request.value(forHTTPHeaderField: "Content-Type"), "image/png")
    }

    func testAnEmptySgidIsAnAPIErrorBeforeAnyPut() async throws {
        let empty = Data(String(decoding: createJSON(), as: UTF8.self).replacingOccurrences(of: sgid, with: "").utf8)
        let mock = transport(create: empty)
        do {
            _ = try await makeTestAccountClient(transport: mock).attachments.upload(.data(Data("x".utf8)), filename: "a.txt")
            XCTFail("Expected api")
        } catch let error as BasecampError {
            guard case .api = error else { return XCTFail("Expected .api, got \(error)") }
        }
        XCTAssertEqual(mock.requests.count, 1)
    }

    func testCompletionIsReportedOnceEvenWhenTheExecutorNeverReportsProgress() async throws {
        let account = try makeExecutorClient(SilentExecutor(create: createJSON())).forAccount("999999999")
        let progress = ProgressLog()
        _ = try await account.attachments.upload(
            .data(Data("hello upload".utf8)), filename: "logo.png", progress: { progress.record($0, $1) })
        XCTAssertEqual(progress.last?.sent, 12)
        XCTAssertEqual(progress.last?.total, 12)
        XCTAssertEqual(progress.completions, 1)

        let empty = ProgressLog()
        _ = try await account.attachments.upload(.data(Data()), filename: "empty.txt", progress: { empty.record($0, $1) })
        XCTAssertEqual(empty.completions, 1)
        XCTAssertEqual(empty.last?.sent, 0)
    }

    func testTheDefaultTransportStillReportsCompletionOnce() async throws {
        let progress = ProgressLog()
        _ = try await makeTestAccountClient(transport: transport()).attachments.upload(
            .data(Data("hello upload".utf8)), filename: "logo.png", progress: { progress.record($0, $1) })
        XCTAssertEqual(progress.completions, 1)
    }

    func testPrepareUploadRefusesConfigureBeforeTheCreate() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let mock = transport()
        do {
            _ = try await makeTestAccountClient(transport: mock).attachments.prepareUpload(
                file: file, requestOptions: RequestOptions(configure: { $0.setValue("v", forHTTPHeaderField: "X-C") }))
            XCTFail("Expected usage")
        } catch let error as BasecampError {
            guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
        }
        XCTAssertEqual(mock.requests.count, 0, "no upload staged that could never be sent")
    }

    func testAGeneratedPreparedRequestRefusesAnAnswerFromAnotherOrigin() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let prepared = try await makeTestAccountClient(transport: transport()).attachments.prepareUploadDirectUpload(
            attachableSgid: sgid, body: .file(file, contentType: "image/png"))
        let foreign = HTTPURLResponse(
            url: URL(string: "https://elsewhere.example.net/landing")!, statusCode: 204,
            httpVersion: "HTTP/1.1", headerFields: [:])
        XCTAssertThrowsError(try prepared.decode(response: foreign, body: nil)) { error in
            guard case .api = error as? BasecampError else { return XCTFail("Expected .api, got \(error)") }
        }
        let own = HTTPURLResponse(url: prepared.urlRequest.url!, statusCode: 204, httpVersion: "HTTP/1.1", headerFields: [:])
        XCTAssertNoThrow(try prepared.decode(response: own, body: nil))
    }

    func testABlankServerHintStillGetsTheUploadHint() {
        let hinted = AttachmentsService.hinted(
            BasecampError.forbidden(message: "no", hint: "   ", requestId: nil), AttachmentsService.putHints)
        XCTAssertEqual((hinted as? BasecampError)?.hint, AttachmentsService.putHints[403])
    }

    func testGeneratedPrepareSiblingBuildsTheSameRequest() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let account = makeTestAccountClient(transport: transport())

        let prepared = try await account.attachments.prepareUploadDirectUpload(
            attachableSgid: sgid, body: .file(file, contentType: "image/png"))

        XCTAssertEqual(prepared.operation.operation, "UploadDirectUpload")
        XCTAssertEqual(prepared.fileURL, file)
        XCTAssertEqual(prepared.urlRequest.httpMethod, "PUT")
        XCTAssertNoThrow(try prepared.decode(status: 204, headers: [:], body: Data()))
        XCTAssertThrowsError(try prepared.decode(status: 403, headers: [:], body: Data())) { error in
            guard case .forbidden = error as? BasecampError else { return XCTFail("\(error)") }
        }
    }
}

private final class ProgressLog: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [(sent: Int64, total: Int64?)] = []
    func record(_ sent: Int64, _ total: Int64?) { lock.withLock { entries.append((sent, total)) } }
    var last: (sent: Int64, total: Int64?)? { lock.withLock { entries.last } }
    var completions: Int { lock.withLock { entries.filter { $0.total == $0.sent }.count } }
}

/// An app executor that answers the create and the PUT without ever calling
/// the body's progress.
private struct SilentExecutor: RequestExecutor {
    let create: Data
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        request.method == "POST"
            ? ExecutorResponse(status: 200, headers: ["Content-Type": "application/json"], body: create)
            : ExecutorResponse(status: 204, headers: [:], body: Data())
    }
}
