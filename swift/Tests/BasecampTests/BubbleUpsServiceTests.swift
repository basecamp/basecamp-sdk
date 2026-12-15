import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// GetBubbleUp (BC3 #15046): a recording's bubble-up status, decoded from the
/// shared fixtures in `spec/fixtures/bubble_ups/`, read relative to this
/// source file so they cannot drift from the copy the other SDKs use.
final class BubbleUpsServiceTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // BasecampTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // swift
            .deletingLastPathComponent()  // <repo root>
        return try Data(
            contentsOf: repoRoot.appendingPathComponent("spec/fixtures/bubble_ups/\(name).json"))
    }

    func testGetBubbleUpReadsANullBubbleUpAt() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("get"))
        let account = makeTestAccountClient(transport: transport)

        let status = try await account.bubbleUps.getBubbleUp(recordingId: 900)

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(transport.lastRequest?.request.url?.path, "/999999999/recordings/900/bubble_up.json")
        XCTAssertFalse(status.bubbled)
        XCTAssertNil(status.bubbleUpAt)
    }

    func testGetBubbleUpReadsAScheduledTime() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("get-scheduled"))
        let account = makeTestAccountClient(transport: transport)

        let status = try await account.bubbleUps.getBubbleUp(recordingId: 900)

        XCTAssertFalse(status.bubbled)
        XCTAssertEqual(status.bubbleUpAt, Date(timeIntervalSince1970: 1_797_408_000))
    }

    func testGetBubbleUpNotFound() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.bubbleUps.getBubbleUp(recordingId: 999)
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
        }
    }
}
