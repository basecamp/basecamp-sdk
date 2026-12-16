import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// Assigning a card to one person, and the current user's notification settings,
/// read through the shared fixtures in `spec/fixtures/`.
final class AssignCardAndNotificationSettingsTests: XCTestCase {

    private func fixture(_ path: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try Data(contentsOf: repoRoot.appendingPathComponent("spec/fixtures/\(path)"))
    }

    private func body(of transport: MockTransport) throws -> [String: Any]? {
        try JSONSerialization.jsonObject(with: XCTUnwrap(transport.lastRequest?.request.httpBody)) as? [String: Any]
    }

    func testAssignSendsTheAssigneeAndReturnsTheCard() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("cards/get.json"))
        let account = makeTestAccountClient(transport: transport)

        let card = try await account.cards.assign(cardId: 42, req: AssignCardRequest(assigneeId: "me"))

        XCTAssertEqual(card.id, 1069479350)
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "POST")
        XCTAssertEqual(
            transport.lastRequest?.request.url?.path.hasSuffix("/card_tables/cards/42/assignments.json"), true)
        XCTAssertEqual(try body(of: transport) as? [String: String], ["assignee_id": "me"])
    }

    func testAssignSomeoneWhoCannotJoinIsNotFound() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 404, data: Data()))

        do {
            _ = try await account.cards.assign(cardId: 42, req: AssignCardRequest(assigneeId: "7"))
            XCTFail("expected not found")
        } catch BasecampError.notFound {
            // expected
        }
    }

    func testReadsSettingsWithNoSnoozeRunning() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("my_notifications/settings.json"))
        let account = makeTestAccountClient(transport: transport)

        let settings = try await account.myNotifications.myNotificationSettings()

        XCTAssertEqual(settings.state, .on)
        XCTAssertFalse(settings.hideBadgeCounts)
        XCTAssertTrue(settings.sortPingsFirst)
        XCTAssertNil(settings.refreshIn)
        XCTAssertNil(settings.refreshAt)
        XCTAssertEqual(transport.lastRequest?.request.url?.path.hasSuffix("/my/notifications.json"), true)
    }

    func testReadsWhenASnoozeEnds() async throws {
        let transport = MockTransport(
            statusCode: 200, data: try fixture("my_notifications/settings_snoozed.json"))
        let account = makeTestAccountClient(transport: transport)

        let settings = try await account.myNotifications.myNotificationSettings()

        XCTAssertEqual(settings.state, .snoozed)
        XCTAssertEqual(settings.refreshIn, 5400)
        XCTAssertNotNil(settings.refreshAt)
    }

    func testUpdateSendsFalse() async throws {
        let transport = MockTransport(
            statusCode: 200, data: try fixture("my_notifications/settings_snoozed.json"))
        let account = makeTestAccountClient(transport: transport)

        let settings = try await account.myNotifications.updateMyNotificationSettings(
            req: UpdateMyNotificationSettingsRequest(sortPingsFirst: false))

        XCTAssertFalse(settings.sortPingsFirst)
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "PUT")
        XCTAssertEqual(try body(of: transport) as? [String: Bool], ["sort_pings_first": false])
    }

    func testEnablePostsAndReturnsTheSettings() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("my_notifications/settings.json"))
        let account = makeTestAccountClient(transport: transport)

        let settings = try await account.myNotifications.enableMyNotifications()

        XCTAssertEqual(settings.state, .on)
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "POST")
        XCTAssertEqual(transport.lastRequest?.request.url?.path, "/999999999/my/notifications.json")
    }

    func testDisableDeletesAndDecodesThe200Body() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("my_notifications/settings_off.json"))
        let account = makeTestAccountClient(transport: transport)

        let settings = try await account.myNotifications.disableMyNotifications()

        XCTAssertEqual(settings.state, .offByChoice)
        XCTAssertNil(settings.refreshIn)
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "DELETE")
    }

    func testEnableForbidden() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 403, data: Data()))

        do {
            _ = try await account.myNotifications.enableMyNotifications()
            XCTFail("expected a forbidden error")
        } catch BasecampError.forbidden {
            // expected
        }
    }

    func testDisableForbidden() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 403, data: Data()))

        do {
            _ = try await account.myNotifications.disableMyNotifications()
            XCTFail("expected a forbidden error")
        } catch BasecampError.forbidden {
            // expected
        }
    }

    func testSettingsUnauthorized() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 401, data: Data()))

        do {
            _ = try await account.myNotifications.myNotificationSettings()
            XCTFail("expected an auth error")
        } catch BasecampError.auth {
            // expected
        }
    }

    func testSnoozeSendsTheDuration() async throws {
        for duration: Int32 in [5400, 0] {
            let transport = MockTransport(
                statusCode: 200, data: try fixture("my_notifications/settings_snoozed.json"))
            let account = makeTestAccountClient(transport: transport)

            let settings = try await account.myNotifications.snoozeMyNotifications(
                req: SnoozeMyNotificationsRequest(duration: duration))

            XCTAssertEqual(settings.state, .snoozed)
            XCTAssertEqual(settings.refreshIn, 5400)
            XCTAssertEqual(transport.lastRequest?.request.httpMethod, "PUT")
            XCTAssertEqual(transport.lastRequest?.request.url?.path, "/999999999/my/notifications/snooze.json")
            XCTAssertEqual(try body(of: transport) as? [String: Int32], ["duration": duration])
        }
    }

    func testSnoozeForbidden() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 403, data: Data()))

        do {
            _ = try await account.myNotifications.snoozeMyNotifications(
                req: SnoozeMyNotificationsRequest(duration: 3600))
            XCTFail("expected a forbidden error")
        } catch BasecampError.forbidden {
            // expected
        }
    }
}
