import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// Publishing a staged attachment (`uploads.create`), with retries enabled
/// throughout: the SDK sends it once, and the caller decides what follows
/// (SPEC.md §18 "Attachment Uploads", "Publishing").
final class UploadsPublishTests: XCTestCase {

    private let request = CreateUploadRequest(
        attachableSgid: "BAh7staged", baseName: "logo", description: "<div>Logo</div>", notify: "everyone",
        visibleToClients: false)

    private func uploadFixture() throws -> Data {
        let fixture = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/fixtures/uploads/get.json")
        return try Data(contentsOf: fixture)
    }

    func testPublishSendsTheStagedAttachmentAndDecodesTheUpload() async throws {
        let transport = MockTransport(statusCode: 201, data: try uploadFixture())
        let account = makeTestAccountClient(transport: transport, enableRetry: true)

        let upload = try await account.uploads.create(vaultId: 2, req: request)

        XCTAssertEqual(upload.id, 1_069_479_400)
        XCTAssertEqual(upload.filename, "logo.png")
        XCTAssertEqual(transport.requests.count, 1)
        let sent = try XCTUnwrap(transport.lastRequest?.request)
        XCTAssertEqual(sent.httpMethod, "POST")
        XCTAssertEqual(sent.url?.path, "/999999999/vaults/2/uploads.json")
        let body = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(sent.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(body.keys), ["attachable_sgid", "base_name", "description", "notify", "visible_to_clients"])
        XCTAssertEqual(body["notify"] as? String, "everyone")
        XCTAssertEqual(body["attachable_sgid"] as? String, "BAh7staged")
        XCTAssertEqual(body["visible_to_clients"] as? Bool, false)
    }

    /// A retry's 404 and 507 leave the first request's outcome unknown, so each
    /// must reach the caller as itself.
    func testNotFoundAndStorageLimitKeepTheirStatus() async throws {
        for (status, retryable) in [(404, false), (507, false), (503, true), (500, true)] {
            let transport = MockTransport(
                statusCode: status, data: Data(#"{"error": "No"}"#.utf8),
                headers: ["Content-Type": "application/json"])
            let account = makeTestAccountClient(transport: transport, enableRetry: true)

            do {
                _ = try await account.uploads.create(vaultId: 2, req: request)
                XCTFail("\(status) must throw")
            } catch let error as BasecampError {
                XCTAssertEqual(error.httpStatusCode, status)
                XCTAssertEqual(error.isRetryable, retryable, "\(status)")
                switch (status, error) {
                case (404, .notFound), (507, .limitExceeded), (500, .api), (503, .api): break
                default: XCTFail("\(status) surfaced as \(error)")
                }
            }
            let posts = transport.requests.filter { $0.request.httpMethod == "POST" }
            XCTAssertEqual(posts.count, 1, "\(status) must not be resent")
            // A status is an answer, not a lost response: no probe.
            XCTAssertFalse(transport.requests.contains { $0.request.httpMethod == "GET" }, "\(status) sends no probe")
        }
    }

    func testALostAnswerIsANetworkErrorAfterOneAttempt() async throws {
        let transport = MockTransport { _ in throw URLError(.networkConnectionLost) }
        let account = makeTestAccountClient(transport: transport, enableRetry: true)

        do {
            _ = try await account.uploads.create(vaultId: 2, req: request)
            XCTFail("a lost answer must throw")
        } catch BasecampError.network {
            // Expected: the caller, not the SDK, decides whether to retry.
        }
        // One attempt at the create, then the one probe a lost answer earns
        // while support is unknown (SPEC §13); its own failure is discarded.
        XCTAssertEqual(transport.requests.map { $0.request.httpMethod }, ["POST", "GET"])
        XCTAssertEqual(transport.requests.last?.request.url?.path, "/999999999/my/profile.json")
    }
}
