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
        // The browser's whole answer, as bc3 gives it at create: the composite
        // reads what it models and passes over the rest, nulls included.
        return Data("""
        {"id": 1046628513, "attachable_sgid": "\(sgid)", "filename": "logo.png", "content_type": "\(contentType)",
         "byte_size": \(byteSize), "previewable": true, "preview_status_url": "https://3.basecampapi.com/999999999/attachments/\(sgid).json",
         "created_at": "2026-12-01T10:00:00.000Z", "updated_at": "2026-12-01T10:00:00.000Z", "processed_at": null,
         "image_representation_id": null, "metadata": {}, "signed_id": "eyJfcmFpbHMiOnsiZGF0YSI6MX19--abc",
         "url": "https://3.basecampapi.com/999999999/attachments/\(sgid)", "caption": null,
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
        XCTAssertEqual(put.url?.path, "/999999999/attachments/direct_uploads/\(sgid).json")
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
        XCTAssertEqual(put.url?.path, "/999999999/attachments/direct_uploads/\(sgid).json")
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
            XCTAssertEqual(error.hint, "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload.")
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
                error.hint, "This direct upload already holds a file, or you can't upload to it. Start a new upload.")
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
        XCTAssertEqual(request.url?.absoluteString, "https://3.basecampapi.com/999999999/attachments/direct_uploads/\(sgid).json")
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
            XCTAssertEqual(hint, "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload.")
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

    // MARK: - Content-MD5

    /// The Content-MD5 of "hello upload", from conformance/vectors/content-md5.json.
    private let helloMD5 = "u5DT3gEmPtJ7lZyy7/An+Q=="

    private func md5Headers(_ request: URLRequest) -> [String] {
        (request.allHTTPHeaderFields ?? [:]).filter { AttachmentsService.isContentMD5Header($0.key) }.map(\.value)
    }

    func testEveryReReadableSourceSendsItsContentMD5OnThePutAlone() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let opens = Counter()
        let sources: [AttachmentsService.UploadSource] = [
            .data(Data("hello upload".utf8)),
            .file(file),
            .stream(length: 12, open: {
                opens.increment()
                return InputStream(data: Data("hello upload".utf8))
            }),
        ]
        for source in sources {
            let mock = transport()
            _ = try await makeTestAccountClient(transport: mock).attachments.upload(source, filename: "logo.png")
            XCTAssertEqual(mock.requests.count, 2)
            XCTAssertEqual(md5Headers(mock.requests[0].request), [], "the create carries no Content-MD5")
            XCTAssertEqual(md5Headers(mock.requests[1].request), [helloMD5], "\(source)")
            XCTAssertEqual(bodyBytes(mock.requests[1].request), Data("hello upload".utf8))
        }
        XCTAssertEqual(opens.value, 2, "the stream is opened once to hash it and once to send it")
    }

    func testARetriedPutResendsTheSameContentMD5() async throws {
        let created = createJSON()
        let puts = Counter()
        let opens = Counter()
        let mock = MockTransport { request in
            let isCreate = request.httpMethod == "POST"
            let status = isCreate ? 200 : (puts.increment() == 1 ? 503 : 204)
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
                headerFields: ["Content-Type": "application/json", "Retry-After": "0"])!
            return (isCreate ? created : Data(), response)
        }
        let account = makeTestAccountClient(transport: mock, enableRetry: true)

        _ = try await account.attachments.upload(
            .stream(length: 12, open: {
                opens.increment()
                return InputStream(data: Data("hello upload".utf8))
            }), filename: "logo.png")

        XCTAssertEqual(mock.requests.count, 3, "the create, the 503 and the resend")
        XCTAssertEqual(md5Headers(mock.requests[1].request), [helloMD5])
        XCTAssertEqual(md5Headers(mock.requests[2].request), [helloMD5])
        XCTAssertEqual(bodyBytes(mock.requests[2].request), Data("hello upload".utf8))
        XCTAssertEqual(opens.value, 3, "hashed once per upload, not once per attempt")
    }

    func testACallersContentMD5IsReplacedOnThePutAndTheirOptionsAreUntouched() async throws {
        let mock = transport()
        let options = RequestOptions(headers: ["cOnTeNt-Md5": "d3Jvbmc=", "X-Trace": "t1"])

        _ = try await makeTestAccountClient(transport: mock).attachments.upload(
            .data(Data("hello upload".utf8)), filename: "logo.png", requestOptions: options)

        let create = mock.requests[0]
        let put = mock.requests[1]
        XCTAssertEqual(md5Headers(put.request), [helloMD5])
        XCTAssertEqual(
            put.requestOptions?.headers.keys.filter(AttachmentsService.isContentMD5Header), ["Content-MD5"],
            "the caller's header is removed, not sent beside the SDK's")
        XCTAssertEqual(put.request.value(forHTTPHeaderField: "X-Trace"), "t1")
        // The create keeps the caller's options as they were: it never gets the
        // digest the SDK computed for the PUT.
        XCTAssertEqual(create.requestOptions?.headers, options.headers)
        XCTAssertFalse(md5Headers(create.request).contains(helloMD5))
        XCTAssertEqual(create.request.value(forHTTPHeaderField: "X-Trace"), "t1")
        XCTAssertEqual(options.headers, ["cOnTeNt-Md5": "d3Jvbmc=", "X-Trace": "t1"])
    }

    func testOnlyTheNameContentMD5InAnyASCIICaseIsReplaced() {
        for name in ["Content-MD5", "content-md5", "CONTENT-MD5", "cOnTeNt-Md5"] {
            XCTAssertTrue(AttachmentsService.isContentMD5Header(name), name)
        }
        for name in ["Content-MD5 ", "Content-MD", "X-Content-MD5", "Content_MD5", ""] {
            XCTAssertFalse(AttachmentsService.isContentMD5Header(name), name)
        }
    }

    func testAnUnreadableSourceFailsBeforeAnythingIsStaged() async throws {
        struct Unopenable: Error {}
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        for attempt in [
            { _ = try await account.attachments.upload(.stream(length: 12, open: { throw Unopenable() }), filename: "a.bin") },
            // A stream that gives fewer bytes than its length would be sent
            // under a digest of other bytes.
            {
                _ = try await account.attachments.upload(
                    .stream(length: 99, open: { InputStream(data: Data("hello upload".utf8)) }), filename: "a.bin")
            },
        ] as [() async throws -> Void] {
            do {
                try await attempt()
                XCTFail("Expected an error")
            } catch {}
        }
        XCTAssertEqual(mock.requests.count, 0, "no upload staged")
    }

    func testTheCreateAndItsValidationAreUnchanged() async throws {
        // bc3 refuses an empty filename or a negative byte_size (400); the
        // composite refuses both before any request, and hashes nothing first.
        let mock = transport()
        let opens = Counter()
        let account = makeTestAccountClient(transport: mock)
        for attempt in [
            { _ = try await account.attachments.upload(.data(Data("x".utf8)), filename: "") },
            {
                _ = try await account.attachments.upload(
                    .stream(length: -1, open: {
                        opens.increment()
                        return InputStream(data: Data())
                    }), filename: "a.bin")
            },
        ] as [() async throws -> Void] {
            do {
                try await attempt()
                XCTFail("Expected usage")
            } catch let error as BasecampError {
                guard case .usage = error else { return XCTFail("Expected .usage, got \(error)") }
            }
        }
        XCTAssertEqual(mock.requests.count, 0)
        XCTAssertEqual(opens.value, 0)
    }

    func testAPreparedUploadCarriesItsContentMD5ThroughSerialization() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)

        let upload = try await account.attachments.prepareUpload(file: file)
        XCTAssertEqual(upload.contentMD5, helloMD5)
        XCTAssertEqual(md5Headers(mock.requests[0].request), [], "the create carries no Content-MD5")

        let restored = try PreparedUpload(serialized: try upload.serialized())
        XCTAssertEqual(restored.contentMD5, helloMD5)
        let request = try await account.attachments.authorize(
            restored, requestOptions: RequestOptions(headers: ["CONTENT-MD5": "d3Jvbmc="]))
        XCTAssertEqual(md5Headers(request), [helloMD5])

        _ = try await account.attachments.sendPreparedUpload(restored)
        XCTAssertEqual(md5Headers(try XCTUnwrap(mock.requests.last).request), [helloMD5])
    }

    func testAnUploadSerializedBeforeContentMD5StillReadsBack() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let mock = transport()
        let account = makeTestAccountClient(transport: mock)
        let upload = try await account.attachments.prepareUpload(file: file)
        var json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: Data(try upload.serialized().utf8)) as? [String: Any])
        XCTAssertNotNil(json.removeValue(forKey: "contentMD5"))

        let legacy = try PreparedUpload(
            serialized: String(decoding: try JSONSerialization.data(withJSONObject: json), as: UTF8.self))

        XCTAssertNil(legacy.contentMD5)
        XCTAssertEqual(legacy.attachment, upload.attachment)
        let legacyRequest = try await account.attachments.authorize(legacy)
        XCTAssertEqual(md5Headers(legacyRequest), [helloMD5], "computed from the file when the record has none")
        _ = try await account.attachments.sendPreparedUpload(legacy)
        XCTAssertEqual(
            md5Headers(try XCTUnwrap(mock.requests.last).request), [helloMD5], "sent in process, it is computed then")
    }

    func testContentMD5MatchesTheSharedVectors() throws {
        let vectors = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // BasecampTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // swift
            .deletingLastPathComponent()  // repository root
            .appendingPathComponent("conformance/vectors/content-md5.json")
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: vectors)) as? [String: Any])
        let cases = try XCTUnwrap(root["cases"] as? [[String: Any]])
        XCTAssertFalse(cases.isEmpty)
        for vector in cases {
            let name = vector["name"] as? String ?? "?"
            let input: Data
            if let text = vector["utf8"] as? String {
                input = Data(text.utf8)
            } else {
                let spec = try XCTUnwrap(vector["repeat"] as? [String: Any], name)
                let byte = try XCTUnwrap((spec["byte"] as? String)?.utf8.first, name)
                input = Data(repeating: byte, count: try XCTUnwrap(spec["count"] as? Int, name))
            }
            let expected = try XCTUnwrap(vector["contentMD5"] as? String, name)
            // CryptoKit where it exists, then the RFC 1321 fallback Linux sends with.
            for usePlatform in [true, false] {
                let label = "\(name), \(usePlatform ? "platform" : "RFC 1321")"
                var whole = ContentMD5(usePlatform: usePlatform)
                whole.update(input)
                XCTAssertEqual(whole.finalize(), expected, "\(label): whole")

                var bytewise = ContentMD5(usePlatform: usePlatform)
                input.withUnsafeBytes { raw in
                    for index in 0..<raw.count { bytewise.update(UnsafeRawBufferPointer(rebasing: raw[index..<(index + 1)])) }
                }
                XCTAssertEqual(bytewise.finalize(), expected, "\(label): a byte at a time")

                var uneven = ContentMD5(usePlatform: usePlatform)
                input.withUnsafeBytes { raw in
                    var start = 0
                    for size in [7, 64, raw.count] {
                        let end = min(start + size, raw.count)
                        uneven.update(UnsafeRawBufferPointer(rebasing: raw[start..<end]))
                        start = end
                    }
                }
                XCTAssertEqual(uneven.finalize(), expected, "\(label): 7, 64, then the rest")
            }
        }
    }

    func testAFileLargerThanOneReadIsHashedInChunks() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("big.bin")
        // The vectors' 1000003 x "a": past many 64 KiB reads, and not a multiple of one.
        try Data(repeating: UInt8(ascii: "a"), count: 1_000_003).write(to: url)
        XCTAssertEqual(
            try AttachmentsService.contentMD5(of: .file(url, contentType: "application/octet-stream")),
            "Wr5RthrYjslmAd+szcM5aQ==")
    }

    // MARK: - Redirects of a direct-upload PUT

    func testDirectUploadRedirectsAreRefused() async throws {
        func request(_ url: String, _ method: String) -> URLRequest {
            var request = URLRequest(url: URL(string: url)!)
            request.httpMethod = method
            return request
        }
        let next = URLRequest(url: URL(string: "https://elsewhere.example.net/landing")!)
        let put = request("https://3.basecampapi.com/999999999/attachments/direct_uploads/\(sgid)", "PUT")
        XCTAssertNil(DirectUploadRedirects.request(next, redirectedFrom: put))
        XCTAssertNil(DirectUploadRedirects.request(
            request("https://3.basecampapi.com/999999999/landing", "GET"), redirectedFrom: put), "same origin too")

        for other in [
            request("https://3.basecampapi.com/999999999/projects/1.json", "PUT"),
            request("https://3.basecampapi.com/999999999/attachments/direct_uploads.json", "POST"),
            request("https://3.basecampapi.com/999999999/attachments/direct_uploads/\(sgid)", "GET"),
        ] {
            XCTAssertEqual(DirectUploadRedirects.request(next, redirectedFrom: other), next, "\(other)")
        }
        XCTAssertEqual(DirectUploadRedirects.request(next, redirectedFrom: nil), next)

        // The rule recognizes the PUT the SDK prepares, not a hand-built copy of it.
        let file = try tempFile("logo.png", "hello upload")
        let account = makeTestAccountClient(transport: transport())
        let upload = try await account.attachments.prepareUpload(file: file)
        let authorized = try await account.attachments.authorize(upload)
        XCTAssertTrue(DirectUploadRedirects.refusesRedirect(of: authorized))
    }

    func testACompletedUploadAnsweredAtAnotherURLIsNotSuccess() async throws {
        let file = try tempFile("logo.png", "hello upload")
        let account = makeTestAccountClient(transport: transport())
        let upload = try await account.attachments.prepareUpload(file: file)
        let request = try await account.attachments.authorize(upload)
        func answer(_ url: URL) -> HTTPURLResponse {
            HTTPURLResponse(url: url, statusCode: 204, httpVersion: "HTTP/1.1", headerFields: [:])!
        }
        // A same-origin redirect a background session followed on its own.
        let moved = answer(URL(string: "https://3.basecampapi.com/999999999/landing")!)

        XCTAssertThrowsError(try upload.decode(response: moved, request: request, body: nil)) { error in
            guard case .api = error as? BasecampError else { return XCTFail("Expected .api, got \(error)") }
        }
        XCTAssertEqual(
            try upload.decode(response: answer(try XCTUnwrap(request.url)), request: request, body: nil).attachableSgid, sgid)
        XCTAssertThrowsError(try upload.decode(response: answer(try XCTUnwrap(request.url)), request: nil, body: nil)) { error in
            guard case .usage = error as? BasecampError else { return XCTFail("Expected .usage, got \(error)") }
        }

        let prepared = try await account.attachments.prepareUploadDirectUpload(
            attachableSgid: sgid, body: .file(file, contentType: "image/png"))
        XCTAssertThrowsError(try prepared.decode(response: moved, body: nil)) { error in
            guard case .api = error as? BasecampError else { return XCTFail("Expected .api, got \(error)") }
        }
    }

    #if canImport(Darwin)
    /// The SDK's own URLSessionTransport, over a URLProtocol that answers every
    /// GET or PUT on the API origin with a 307 elsewhere and anything elsewhere
    /// with 204.
    func testTheSDKsOwnTransportDoesNotFollowARedirectedUpload() async throws {
        let log = RedirectingProtocol.log
        log.reset(create: createJSON())
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [RedirectingProtocol.self]
        let session = URLSession(configuration: configuration)
        let transport = URLSessionTransport(session: session)
        let account = BasecampClient(
            tokenProvider: StaticTokenProvider("test-token"), userAgent: "test-suite",
            config: BasecampConfig(baseURL: "https://3.basecampapi.com"), transport: transport
        ).forAccount("999999999")

        // The control: a read's redirect is followed, so the protocol can
        // redirect. No write's is (SPEC §13 "Redirect Handling").
        var other = URLRequest(url: URL(string: "https://3.basecampapi.com/999999999/projects/1.json")!)
        other.httpMethod = "GET"
        _ = try await transport.data(for: other, requestOptions: .init())
        XCTAssertTrue(log.hosts.contains("elsewhere.example.net"), "\(log.hosts)")

        // An ordinary API write's 307 off the origin is not followed either:
        // the 307 is its answer, and the other host is never asked.
        log.reset(create: createJSON())
        var write = URLRequest(url: URL(string: "https://3.basecampapi.com/999999999/projects/1.json")!)
        write.httpMethod = "PUT"
        let (_, answer) = try await transport.data(
            for: write, body: .data(Data("{}".utf8), contentType: "application/json"), requestOptions: .init())
        XCTAssertEqual((answer as? HTTPURLResponse)?.statusCode, 307)
        XCTAssertEqual(log.hosts, ["3.basecampapi.com"])

        log.reset(create: createJSON())
        do {
            _ = try await account.attachments.upload(.data(Data("hello upload".utf8)), filename: "logo.png")
            XCTFail("Expected the unfollowed redirect as an error")
        } catch let error as BasecampError {
            guard case .api(_, let status, _, _, _, _) = error else { return XCTFail("Expected .api, got \(error)") }
            XCTAssertEqual(status, 307)
        }
        XCTAssertEqual(log.hosts, ["3.basecampapi.com", "3.basecampapi.com"], "the redirect's target is never asked")
    }
    #endif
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

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    @discardableResult func increment() -> Int { lock.withLock { count += 1; return count } }
    var value: Int { lock.withLock { count } }
}

#if canImport(Darwin)
private final class RedirectingProtocol: URLProtocol, @unchecked Sendable {
    final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private var _hosts: [String] = []
        private var _create = Data()
        var hosts: [String] { lock.withLock { _hosts } }
        var create: Data { lock.withLock { _create } }
        func reset(create: Data) { lock.withLock { _hosts = []; _create = create } }
        func record(_ host: String) { lock.withLock { _hosts.append(host) } }
    }
    static let log = Log()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        Self.log.record(url.host ?? "")
        if url.host == "3.basecampapi.com", request.httpMethod == "PUT" || request.httpMethod == "GET" {
            let target = URL(string: "https://elsewhere.example.net/landing")!
            let response = HTTPURLResponse(
                url: url, statusCode: 307, httpVersion: "HTTP/1.1", headerFields: ["Location": target.absoluteString])!
            var next = request
            next.url = target
            client?.urlProtocol(self, wasRedirectedTo: next, redirectResponse: response)
            // Followed, the session drops this load and starts the target's;
            // refused, the 307 is the answer.
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocolDidFinishLoading(self)
            return
        }
        let isCreate = url.host == "3.basecampapi.com" && request.httpMethod == "POST"
        let response = HTTPURLResponse(
            url: url, statusCode: isCreate ? 200 : 204, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "application/json"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if isCreate { client?.urlProtocol(self, didLoad: Self.log.create) }
        client?.urlProtocolDidFinishLoading(self)
    }
}
#endif
