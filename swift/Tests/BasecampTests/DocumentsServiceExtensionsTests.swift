import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// Thread-safe capture of requests seen by the mock transport.
private final class DocumentRequestLog: @unchecked Sendable {
    private let lock = NSLock()
    private var _methods: [String] = []
    private var _putBody: [String: Any]?

    var methods: [String] { lock.withLock { _methods } }
    var putBody: [String: Any]? { lock.withLock { _putBody } }

    func record(_ request: URLRequest) {
        lock.withLock {
            _methods.append(request.httpMethod ?? "?")
            if request.httpMethod == "PUT",
                let data = request.httpBody ?? request.documentBodyStreamData()
            {
                _putBody = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            }
        }
    }
}

extension URLRequest {
    /// URLSession moves httpBody into a stream in some paths; drain it if needed.
    fileprivate func documentBodyStreamData() -> Data? {
        guard let stream = httpBodyStream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        let bufferSize = 4096
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }
        while stream.hasBytesAvailable {
            let read = stream.read(buffer, maxLength: bufferSize)
            if read <= 0 { break }
            data.append(buffer, count: read)
        }
        return data
    }
}

private final class DocumentOperationRecorder: BasecampHooks, @unchecked Sendable {
    private let lock = NSLock()
    private var _operations: [String] = []

    var operations: [String] { lock.withLock { _operations } }

    func onOperationStart(_ info: OperationInfo) {
        lock.withLock { _operations.append(info.operation) }
    }
}

/// Full document JSON on wire (snake_case) keys, with both writable fields —
/// `title` and `content` — populated.
private func fullDocumentJSON(id: Int = 42) -> [String: Any] {
    [
        "id": id,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2026-01-01T00:00:00Z",
        "updated_at": "2026-01-01T00:00:00Z",
        "title": "Kickoff notes",
        "inherits_status": true,
        "type": "Document",
        "url": "https://3.basecampapi.com/999999999/buckets/1/documents/\(id).json",
        "app_url": "https://3.basecamp.com/999999999/buckets/1/documents/\(id)",
        "parent": [
            "id": 2, "title": "Docs & Files", "type": "Vault",
            "url": "https://3.basecampapi.com/999999999/buckets/1/vaults/2.json",
            "app_url": "https://3.basecamp.com/999999999/buckets/1/vaults/2",
        ] as [String: Any],
        "bucket": ["id": 1, "name": "Project", "type": "Project"] as [String: Any],
        "creator": ["id": 1, "name": "Test User"] as [String: Any],
        "content_attachments": [],
        "content": "<p>From the kickoff</p>",
        "position": 1,
    ]
}

/// The `update` / `edit` composites and the `replace` beside them.
///
/// Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113). `update`
/// is one PUT of the fields the caller set; `edit` reads, then PUTs the fields
/// its closure assigned; `replace` writes both fields, sending an unset one as
/// `""`.
final class DocumentsServiceExtensionsTests: XCTestCase {

    // MARK: - isolation (SE-0420)

    /// The closure runs on the caller's actor, so a `@MainActor` caller's
    /// closure runs on the main thread. Without `isolation: #isolation` it
    /// ran on the cooperative pool in a Swift 5 client, and a Swift 6 client
    /// couldn't capture main-actor state in it at all.
    @MainActor
    func testEdit_closureRunsOnTheCallersActor() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)
        var ranOnMainThread = false

        _ = try await account.documents.edit(documentId: 1) { fields in
            ranOnMainThread = Thread.isMainThread
            fields.title = "x"
        }

        XCTAssertTrue(ranOnMainThread)
    }

    private func makeDocumentsClient(
        log: DocumentRequestLog,
        hooks: (any BasecampHooks)? = nil
    ) throws -> AccountClient {
        let documentData = try JSONSerialization.data(withJSONObject: fullDocumentJSON())
        let transport = MockTransport { request in
            log.record(request)
            return (
                documentData,
                makeHTTPResponse(
                    url: request.url!.absoluteString,
                    statusCode: 200,
                    headers: ["Content-Type": "application/json"]
                )
            )
        }
        return makeTestAccountClient(transport: transport, hooks: hooks)
    }

    // MARK: - update (one PUT of the set fields)

    func testUpdate_isOnePutOfExactlyTheSetFields() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        let document = try await account.documents.update(
            documentId: 42, req: UpdateDocumentRequest(title: "Kickoff notes, revised"))

        XCTAssertEqual(document.id, 42)
        XCTAssertEqual(log.methods, ["PUT"], "update makes no read")
        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary, ["title": "Kickoff notes, revised"] as NSDictionary,
            "content was never named, so it stays off the PUT and Basecamp keeps it")
    }

    func testUpdate_explicitEmptyStringIsSent() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        _ = try await account.documents.update(documentId: 42, req: UpdateDocumentRequest(content: ""))

        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["content": ""] as NSDictionary)
    }

    func testUpdate_nothingSetSendsAnEmptyBody() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        _ = try await account.documents.update(documentId: 42, req: UpdateDocumentRequest())

        XCTAssertEqual(log.methods, ["PUT"])
        XCTAssertEqual(try XCTUnwrap(log.putBody).count, 0, "nothing set, nothing filled")
    }

    func testUpdate_hooksObserveReplaceOnly() async throws {
        let log = DocumentRequestLog()
        let recorder = DocumentOperationRecorder()
        let account = try makeDocumentsClient(log: log, hooks: recorder)

        _ = try await account.documents.update(
            documentId: 42, req: UpdateDocumentRequest(title: "observed"))

        XCTAssertEqual(recorder.operations, ["ReplaceDocument"])
    }

    // MARK: - content_version

    /// Serves a read at version 1069479400 and refuses every PUT with `conflict`,
    /// as when someone saved the document since.
    private func makeStaleClient(log: DocumentRequestLog, conflict: [String: Any]) throws -> AccountClient {
        var document = fullDocumentJSON()
        document["content_version"] = "1069479400"
        let documentData = try JSONSerialization.data(withJSONObject: document)
        let conflictData = try JSONSerialization.data(withJSONObject: conflict)
        let transport = MockTransport { request in
            log.record(request)
            let put = request.httpMethod == "PUT"
            return (
                put ? conflictData : documentData,
                makeHTTPResponse(
                    url: request.url!.absoluteString,
                    statusCode: put ? 409 : 200,
                    headers: ["Content-Type": "application/json"]
                )
            )
        }
        return makeTestAccountClient(transport: transport)
    }

    func testUpdate_staleVersionIsRefusedWithTheVersionBasecampHoldsNow() async throws {
        let log = DocumentRequestLog()
        let account = try makeStaleClient(log: log, conflict: ["error": "It changed.", "content_version": "1069479412"])

        do {
            _ = try await account.documents.update(
                documentId: 42, req: UpdateDocumentRequest(content: "new", contentVersion: "1"))
            XCTFail("Expected a conflict")
        } catch let error as BasecampError {
            guard case .contentVersionConflict(_, let version, _, _, _) = error else { return XCTFail("got \(error)") }
            XCTAssertEqual(version, "1069479412")
            XCTAssertEqual(error.httpStatusCode, 409)
            XCTAssertFalse(error.isRetryable)
        }
        XCTAssertEqual(log.methods, ["PUT"])
        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary, ["content": "new", "content_version": "1"] as NSDictionary)
    }

    func testEdit_anEditSavedBetweenTheReadAndTheWriteIsNotOverwritten() async throws {
        let log = DocumentRequestLog()
        let account = try makeStaleClient(log: log, conflict: ["error": "It changed.", "content_version": "1069479412"])

        do {
            _ = try await account.documents.edit(documentId: 42) { $0.title = "New" }
            XCTFail("Expected a conflict")
        } catch BasecampError.contentVersionConflict {}
        XCTAssertEqual(log.methods, ["GET", "PUT"])
        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary,
            ["title": "New", "content_version": "1069479400"] as NSDictionary)
    }

    func testReplace_givenOnlyAVersionClearsNothing() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        _ = try await account.documents.replace(documentId: 42, req: ReplaceDocumentRequest(contentVersion: "1"))

        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["content_version": "1"] as NSDictionary)
    }

    func testUpdate_aConflictNamingNoVersionStaysAPlainApiError() async throws {
        let account = try makeStaleClient(log: DocumentRequestLog(), conflict: ["error": "Someone is editing"])

        do {
            _ = try await account.documents.update(documentId: 42, req: UpdateDocumentRequest(content: "new"))
            XCTFail("Expected an error")
        } catch let error as BasecampError {
            guard case .api(_, let status, _, _, _, _) = error else { return XCTFail("got \(error)") }
            XCTAssertEqual(status, 409)
        }
    }

    // MARK: - edit (a PUT of the assigned fields)

    func testEdit_sendsOnlyTheAssignedFields() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        let document = try await account.documents.edit(documentId: 42) { fields in
            XCTAssertEqual(fields.title, "Kickoff notes")
            XCTAssertEqual(fields.content, "<p>From the kickoff</p>")
            fields.title = "🚨 " + fields.title
        }

        XCTAssertEqual(document.id, 42)
        XCTAssertEqual(log.methods, ["GET", "PUT"])
        XCTAssertEqual(try XCTUnwrap(log.putBody) as NSDictionary, ["title": "🚨 Kickoff notes"] as NSDictionary)
    }

    func testEdit_clearsContentPresentAndEmpty() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        _ = try await account.documents.edit(documentId: 42) { fields in
            fields.content = ""
        }

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary, ["content": ""] as NSDictionary,
            "a clear is an explicit \"\", never JSON null (SPEC §18 body compaction)")
    }

    func testEdit_assigningTheValueReadStillSendsIt() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        _ = try await account.documents.edit(documentId: 42) { $0.content = "<p>From the kickoff</p>" }

        XCTAssertEqual(
            try XCTUnwrap(log.putBody) as NSDictionary, ["content": "<p>From the kickoff</p>"] as NSDictionary)
    }

    func testEdit_assigningNothingSendsNoPutAndReturnsTheRead() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        let document = try await account.documents.edit(documentId: 42) { _ in }

        XCTAssertEqual(log.methods, ["GET"])
        XCTAssertEqual(document.title, "Kickoff notes")
    }

    func testEdit_closureErrorAbortsWithoutPut() async throws {
        struct Abort: Error {}
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        do {
            _ = try await account.documents.edit(documentId: 42) { fields in
                fields.title = "never written"
                throw Abort()
            }
            XCTFail("expected the closure error to propagate")
        } catch is Abort {
            // expected
        }

        XCTAssertEqual(log.methods, ["GET"], "no PUT after a closure error")
    }

    // MARK: - replace (full-replacement PUT, explicit clears)

    func testReplace_sendsTheUnsetFieldClearedWithNoGet() async throws {
        let log = DocumentRequestLog()
        let recorder = DocumentOperationRecorder()
        let account = try makeDocumentsClient(log: log, hooks: recorder)

        let document = try await account.documents.replace(
            documentId: 42, req: ReplaceDocumentRequest(title: "the whole new document"))

        XCTAssertEqual(document.id, 42)
        XCTAssertEqual(log.methods, ["PUT"], "replace must not GET")
        let body = try XCTUnwrap(log.putBody)
        XCTAssertEqual(body["title"] as? String, "the whole new document")
        // The raw path is destructive by design: what the caller left unset is
        // sent as "", so the clear holds on a server that keeps what a body omits.
        XCTAssertEqual(body["content"] as? String, "", "an unset content is sent cleared")
        XCTAssertEqual(recorder.operations, ["ReplaceDocument"])

        _ = try await account.documents.replace(
            documentId: 42, req: ReplaceDocumentRequest(content: "<p>body</p>"))
        let contentOnly = try XCTUnwrap(log.putBody)
        XCTAssertEqual(contentOnly["title"] as? String, "", "an unset title is sent cleared")
        XCTAssertEqual(contentOnly["content"] as? String, "<p>body</p>", "a caller-set value wins over the fill")
    }

    /// ReplaceDocument has no required member, and a request with nothing set
    /// goes out as is: bc3 answers an empty body with a 200 that changes
    /// nothing, where two clears would wipe the document.
    func testReplace_withNoMemberSetSendsAnEmptyBody() async throws {
        let log = DocumentRequestLog()
        let account = try makeDocumentsClient(log: log)

        _ = try await account.documents.replace(documentId: 42, req: ReplaceDocumentRequest())

        let body = try XCTUnwrap(log.putBody)
        XCTAssertTrue(body.isEmpty, "nothing set, nothing filled: got \(body)")
    }
}

// SPEC §18 / §13: a composite hands its request options to every request it makes.
extension DocumentsServiceExtensionsTests {
    func testUpdateAndEditPassTheirRequestOptionsToEveryRequest() async throws {
        let executor = TestExecutor { _ in
            ExecutorResponse(
                status: 200, headers: ["Content-Type": "application/json"],
                body: try JSONSerialization.data(withJSONObject: fullDocumentJSON()))
        }
        let documents = try makeExecutorClient(executor).forAccount("999999999").documents

        _ = try await documents.update(documentId: 42, req: UpdateDocumentRequest(title: "x"), requestOptions: tracedOptions)
        _ = try await documents.edit(documentId: 42, requestOptions: tracedOptions) { $0.title = "y" }

        XCTAssertEqual(executor.requests.map(\.method), ["PUT", "GET", "PUT"])
        XCTAssertTrue(allTraced(executor.requests))
    }
}
