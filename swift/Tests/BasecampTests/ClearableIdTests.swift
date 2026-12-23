import Foundation
import XCTest

@testable import Basecamp
@testable import BasecampGenerator
@testable import BasecampSDKCore

/// SPEC §18: a clearable id in a request body leaves, sets or clears the stored
/// id, and the clear is `""`, never null.
final class ClearableIdTests: XCTestCase {

    // MARK: - The request

    /// The whole body an update sends, so a dropped or null category fails.
    private func sentUpdate(_ req: UpdateMessageRequest) async throws -> String {
        let message: [String: Any] = [
            "id": 3, "subject": "Weekly Update", "content": "Hi", "content_attachments": [],
            "app_url": "https://3.basecamp.com/1/buckets/1/messages/3",
            "url": "https://3.basecampapi.com/1/buckets/1/messages/3.json",
            "created_at": "2026-01-01T00:00:00Z", "updated_at": "2026-01-01T00:00:00Z",
            "status": "active", "title": "Weekly Update", "type": "Message",
            "inherits_status": false, "visible_to_clients": false,
            "bucket": ["id": 1, "name": "Project", "type": "Project"] as [String: Any],
            "creator": ["id": 1, "name": "Test User"] as [String: Any],
            "parent": ["id": 4, "title": "Message Board", "type": "Message::Board",
                        "app_url": "https://3.basecamp.com/1/buckets/1/message_boards/4",
                        "url": "https://3.basecampapi.com/1/buckets/1/message_boards/4.json"] as [String: Any],
        ]
        let transport = MockTransport(statusCode: 200, data: try JSONSerialization.data(withJSONObject: message))
        _ = try await makeTestAccountClient(transport: transport).messages.update(messageId: 3, req: req)
        let body = try XCTUnwrap(transport.lastRequest?.request.httpBody)
        let object = try JSONSerialization.jsonObject(with: body)
        return String(decoding: try JSONSerialization.data(withJSONObject: object, options: .sortedKeys), as: UTF8.self)
    }

    func testAnUnsetCategoryIsLeftAlone() async throws {
        let sent = try await sentUpdate(UpdateMessageRequest(subject: "Hello"))
        XCTAssertEqual(sent, #"{"subject":"Hello"}"#)
    }

    func testAnIdSetsTheCategory() async throws {
        let sent = try await sentUpdate(UpdateMessageRequest(categoryId: .to(7), subject: "Hello"))
        XCTAssertEqual(sent, #"{"category_id":7,"subject":"Hello"}"#)
    }

    func testAClearRemovesTheCategory() async throws {
        let sent = try await sentUpdate(UpdateMessageRequest(categoryId: .clear, subject: "Hello"))
        XCTAssertEqual(sent, #"{"category_id":"","subject":"Hello"}"#)
    }

    /// The calls that compiled while `categoryId` was an `Int?` still do, and
    /// still mean the same.
    func testTheInitStillTakesAPlainId() {
        let id = 7
        let some: Int? = 7
        let none: Int? = nil
        XCTAssertEqual(UpdateMessageRequest(categoryId: 7).categoryId, .to(7))
        XCTAssertEqual(UpdateMessageRequest(categoryId: id).categoryId, .to(7))
        XCTAssertEqual(UpdateMessageRequest(categoryId: some, subject: "Hello").categoryId, .to(7))
        XCTAssertNil(UpdateMessageRequest(categoryId: none).categoryId)
        XCTAssertNil(UpdateMessageRequest(categoryId: nil).categoryId)
        var request = UpdateMessageRequest()
        request.categoryId = 7
        XCTAssertEqual(request.categoryId, .to(7))
    }

    // MARK: - The type

    func testAnIdChangeReadsBackOnlyWhatItWrites() throws {
        for (change, wire) in [(IdChange.clear, #"[""]"#), (.to(42), "[42]")] {
            XCTAssertEqual(String(decoding: try JSONEncoder().encode([change]), as: UTF8.self), wire)
            XCTAssertEqual(try JSONDecoder().decode([IdChange].self, from: Data(wire.utf8)), [change])
        }
        for wire in ["[null]", #"["42"]"#, "[true]", "[1.5]"] {
            XCTAssertThrowsError(try JSONDecoder().decode([IdChange].self, from: Data(wire.utf8)), wire)
        }
    }

    // MARK: - The generator

    private let clearable: [String: Any] = [:]

    private func requestModel(_ properties: [String: Any]) -> String {
        emitRequestModel(
            schemaName: "UpdateWidgetRequestContent",
            schemas: ["UpdateWidgetRequestContent": ["type": "object", "properties": properties]])
    }

    func testAClearableIntegerIsAnIdChangeAndTheOthersKeepTheirTypes() {
        let code = requestModel([
            "owner_id": ["type": "integer", "format": "int64", "x-basecamp-clearable": clearable] as [String: Any],
            "shelf_id": ["type": "integer", "format": "int64"],
            "due_on": ["type": "string", "format": "date", "x-basecamp-clearable": clearable] as [String: Any],
        ])
        XCTAssertTrue(code.contains("    public var ownerId: IdChange?\n"), code)
        XCTAssertTrue(code.contains("    public var shelfId: Int?\n"), code)
        XCTAssertTrue(code.contains("    public var dueOn: String?\n"), code)
        XCTAssertTrue(code.contains("    public init(dueOn: String? = nil, ownerId: IdChange? = nil, shelfId: Int? = nil) {\n"), code)
        XCTAssertTrue(code.contains([
            "    @_disfavoredOverload",
            "    public init(dueOn: String? = nil, ownerId: Int?, shelfId: Int? = nil) {",
            "        self.init(",
            "            dueOn: dueOn,",
            "            ownerId: ownerId.map(IdChange.to),",
            "            shelfId: shelfId",
            "        )",
            "    }",
            "",
        ].joined(separator: "\n")), code)
    }

    func testARequestWithNoClearableIdHasOneInit() {
        let code = requestModel(["due_on": ["type": "string", "x-basecamp-clearable": clearable] as [String: Any]])
        XCTAssertEqual(code.components(separatedBy: "public init(").count, 2, code)
        XCTAssertFalse(code.contains("IdChange"), code)
    }

    func testAClearableMemberThatCannotSayAllThreeIsRefused() {
        let integer: [String: Any] = ["type": "integer", "x-basecamp-clearable": clearable]
        XCTAssertNil(clearableRefusal(integer, at: "Widget.owner_id", required: false))
        XCTAssertNil(clearableRefusal(["type": "boolean"], at: "Widget.pinned", required: true))
        XCTAssertEqual(
            clearableRefusal(integer, at: "Widget.owner_id", required: true),
            "Widget.owner_id: x-basecamp-clearable on a required member, which can never be left alone")
        XCTAssertEqual(
            clearableRefusal(["type": "boolean", "x-basecamp-clearable": clearable], at: "Widget.pinned", required: false),
            "Widget.pinned: x-basecamp-clearable is supported on a string or an integer only")
    }
}
