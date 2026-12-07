import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

/// The five id-addressed operations added for SPEC §24's links: bookmarking a
/// readable, marking it unread or read, and starring or unstarring a bucket.
final class LinkAddressedOperationsTests: XCTestCase {
    private func sentPath(_ transport: MockTransport) -> String {
        URLComponents(string: transport.lastRequest!.request.url!.absoluteString)!.percentEncodedPath
    }

    private func assertForbidden(
        _ call: (AccountClient) async throws -> Void, file: StaticString = #filePath, line: UInt = #line
    ) async {
        let transport = MockTransport(statusCode: 403, data: Data(#"{"error":"Access denied"}"#.utf8))
        do {
            try await call(makeTestAccountClient(transport: transport))
            XCTFail("expected forbidden", file: file, line: line)
        } catch let error as BasecampError {
            guard case .forbidden = error else {
                return XCTFail("expected .forbidden, got \(error)", file: file, line: line)
            }
        } catch {
            XCTFail("expected BasecampError, got \(error)", file: file, line: line)
        }
    }

    func testBookmarkReadable() async throws {
        let transport = MockTransport(statusCode: 204)
        try await makeTestAccountClient(transport: transport).bookmarks.bookmarkReadable(readableSgid: "BAh7--a/b")
        XCTAssertEqual(transport.lastRequest!.request.httpMethod, "PUT")
        XCTAssertEqual(sentPath(transport), "/999999999/my/bookmarks/BAh7--a%2Fb.json")
    }

    func testBookmarkReadableForbidden() async {
        await assertForbidden { try await $0.bookmarks.bookmarkReadable(readableSgid: "s") }
    }

    func testMarkReadableUnread() async throws {
        let transport = MockTransport(statusCode: 200)
        try await makeTestAccountClient(transport: transport).myNotifications.markReadableUnread(readableSgid: "sgid")
        XCTAssertEqual(transport.lastRequest!.request.httpMethod, "POST")
        XCTAssertEqual(sentPath(transport), "/999999999/my/unreads/sgid.json")
    }

    func testMarkReadableUnreadForbidden() async {
        await assertForbidden { try await $0.myNotifications.markReadableUnread(readableSgid: "s") }
    }

    func testMarkReadableRead() async throws {
        let transport = MockTransport(statusCode: 200)
        try await makeTestAccountClient(transport: transport).myNotifications.markReadableRead(readableSgid: "sgid")
        XCTAssertEqual(transport.lastRequest!.request.httpMethod, "DELETE")
        XCTAssertEqual(sentPath(transport), "/999999999/my/unreads/sgid.json")
    }

    func testMarkReadableReadForbidden() async {
        await assertForbidden { try await $0.myNotifications.markReadableRead(readableSgid: "s") }
    }

    func testStarBucket() async throws {
        let transport = MockTransport(statusCode: 204)
        try await makeTestAccountClient(transport: transport).projects.starBucket(bucketId: 5)
        XCTAssertEqual(transport.lastRequest!.request.httpMethod, "POST")
        XCTAssertEqual(sentPath(transport), "/999999999/buckets/5/stars.json")
    }

    func testStarBucketForbidden() async {
        // 403 when the account cannot pin projects (SPEC §24 inventory).
        await assertForbidden { try await $0.projects.starBucket(bucketId: 5) }
    }

    func testUnstarBucket() async throws {
        let transport = MockTransport(statusCode: 204)
        try await makeTestAccountClient(transport: transport).projects.unstarBucket(bucketId: 5)
        XCTAssertEqual(transport.lastRequest!.request.httpMethod, "DELETE")
        XCTAssertEqual(sentPath(transport), "/999999999/buckets/5/stars.json")
    }

    func testUnstarBucketForbidden() async {
        await assertForbidden { try await $0.projects.unstarBucket(bucketId: 5) }
    }
}
