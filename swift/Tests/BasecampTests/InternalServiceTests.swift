import XCTest

@testable import Basecamp

/// Tests for the generated `InternalService`: operations only first-party
/// clients (Basecamp's own apps and CLI) may call. Personal access tokens and
/// third-party OAuth clients are refused with 404 (401 for the device
/// operations, which their tests pin), which
/// `navigationAssignments`' error path pins; `navigationPings` pins the 403 a
/// caller who cannot ping gets.
final class InternalServiceTests: XCTestCase {
    private func url(_ transport: MockTransport) -> URLComponents? {
        transport.lastRequest?.request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
    }

    private func pingJSON(id: Int, title: String, named: Bool, campfireId: Int, extra: String) -> String {
        """
        {
            "id": \(id),
            "created_at": "2026-11-30T09:00:00.000Z",
            "updated_at": "2026-12-01T14:05:00.000Z",
            "title": "\(title)",
            "named": \(named),
            "avatar_url": "https://3.basecamp-static.com/195539477/circles/\(id)/avatar",
            "url": "https://3.basecampapi.com/195539477/circles/\(id)",
            "app_url": "https://3.basecamp.com/195539477/circles/\(id)",
            "bookmark_url": "https://3.basecampapi.com/195539477/my/bookmarks/BAh7.json",
            "room_url": "https://3.basecampapi.com/195539477/buckets/\(id)/chats/\(campfireId).json",
            "links": {
                "lines": "https://3.basecampapi.com/195539477/buckets/\(id)/chats/\(campfireId)/lines.json",
                "files": "https://3.basecampapi.com/195539477/buckets/\(id)/chats/\(campfireId)/uploads.json"
            },
            "people": [{"id": 1049715914, "name": "Victor Cooper"}],
            \(extra)
        }
        """
    }

    // MARK: - NavigationPings

    func testNavigationPingsDecodesUnreadsAndRecents() async throws {
        let unread = pingJSON(
            id: 2085958600, title: "Launch crew", named: true, campfireId: 1069479600,
            extra: """
                "unread_count": 3,
                "unread_at": "2026-12-01T14:05:00.000Z",
                "read_at": "2026-12-01T10:00:00.000Z",
                "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--a1b2.json",
                "text_excerpt": "Ship it Friday?",
                "text_excerpt_author": {"id": 1049715914, "name": "Victor Cooper"}
                """)
        let recent = pingJSON(
            id: 2085958601, title: "Cheryl Walters", named: false, campfireId: 1069479601,
            extra: """
                "text_excerpt": "Thanks!",
                "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--c3d4.json"
                """)
        let transport = MockTransport(
            statusCode: 200, data: Data(#"{"unreads": [\#(unread)], "recents": [\#(recent)]}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let nav = try await account.internal.navigationPings(options: NavigationPingsInternalOptions(limit: 5))

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(url(transport)?.path, "/999999999/my/navigation/pings.json")
        XCTAssertEqual(url(transport)?.queryItems, [URLQueryItem(name: "limit", value: "5")])
        XCTAssertEqual(nav.unreads.count, 1)
        XCTAssertEqual(nav.unreads[0].id, 2085958600)
        XCTAssertEqual(nav.unreads[0].unreadCount, 3)
        XCTAssertEqual(nav.unreads[0].textExcerpt, "Ship it Friday?")
        XCTAssertEqual(nav.unreads[0].textExcerptAuthor?.name, "Victor Cooper")
        XCTAssertEqual(nav.recents?.map(\.id), [2085958601])
    }

    func testNavigationPingsWithoutRecentsLeavesThemAbsent() async throws {
        let transport = MockTransport(statusCode: 200, data: Data(#"{"unreads": []}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let nav = try await account.internal.navigationPings()

        XCTAssertTrue(nav.unreads.isEmpty)
        XCTAssertNil(nav.recents, "recents is absent, not empty, when there are none")
        XCTAssertNil(url(transport)?.queryItems, "no limit is sent unless one is set")
    }

    func testNavigationPingsForbiddenWhenPingsAreDisabled() async throws {
        let transport = MockTransport(
            statusCode: 403, data: Data(#"{"error":"Pings have been disabled"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.internal.navigationPings()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
            XCTAssertEqual(error.httpStatusCode, 403)
        }
    }

    // MARK: - NavigationAssignments

    func testNavigationAssignmentsDecodesBothLists() async throws {
        let transport = MockTransport(
            statusCode: 200, data: Data(#"{"priorities": [], "non_priorities": []}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let nav = try await account.internal.navigationAssignments()

        XCTAssertTrue(nav.priorities.isEmpty)
        XCTAssertTrue(nav.nonPriorities.isEmpty)
        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(url(transport)?.path, "/999999999/my/navigation/assignment.json")
    }

    func testNavigationAssignmentsNotFoundForARefusedClient() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.internal.navigationAssignments()
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
            XCTAssertEqual(error.httpStatusCode, 404)
        }
    }

    // MARK: - TimeZoneSuggestion

    func testTimeZoneSuggestionReadsTheZoneToOffer() async throws {
        let transport = MockTransport(
            statusCode: 200,
            data: Data(#"""
                {"time_zone_name": "London", "time_zone_label": "London", "current_time_zone_label": "UTC",
                 "parts_on": "2027-03-28", "difference": 3600}
                """#.utf8))
        let account = makeTestAccountClient(transport: transport)

        let suggestion = try await account.internal.timeZoneSuggestion(deviceTimeZoneName: "Europe/London")

        XCTAssertEqual(suggestion?.timeZoneName, "London")
        XCTAssertEqual(suggestion?.difference, 3600)
        XCTAssertEqual(url(transport)?.path, "/999999999/my/time_zone_suggestion.json")
        XCTAssertEqual(url(transport)?.query, "device_time_zone_name=Europe/London")
    }

    func testTimeZoneSuggestionIsNilWhenThereIsNone() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 204, data: Data()))

        let suggestion = try await account.internal.timeZoneSuggestion(deviceTimeZoneName: "Etc/UTC")

        XCTAssertNil(suggestion)
    }

    // MARK: - Devices
    //
    // Device registration (Internal::DevicesController). Unlike the navigation
    // reads, bc3 refuses a client it does not trust with 401, not 404.

    private let deviceJSON = """
        {
          "id": 1069479901,
          "user_id": 1049715920,
          "name": "Annie's iPhone",
          "platform": "ios",
          "token": "apns-device-token",
          "uuid": "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
          "created_at": "2026-11-30T09:00:00.000Z",
          "updated_at": "2026-12-01T14:05:00.000Z"
        }
        """

    private func sentJSON(_ transport: MockTransport) throws -> [String: Any] {
        let sent = try XCTUnwrap(transport.lastRequest?.request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: sent) as? [String: Any])
    }

    func testCreateDevicePostsAFlatBodyAndDecodesTheDevice() async throws {
        let transport = MockTransport(statusCode: 200, data: Data(deviceJSON.utf8))
        let account = makeTestAccountClient(transport: transport)

        let device = try await account.internal.createDevice(req: CreateDeviceRequest(
            name: "Annie's iPhone", platform: .ios,
            token: "apns-device-token", uuid: "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77"))

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "POST")
        XCTAssertEqual(url(transport)?.path, "/999999999/internal/devices.json")
        let sent = try sentJSON(transport)
        XCTAssertEqual(Set(sent.keys), ["name", "token", "platform", "uuid"], "flat, with no device wrapper")
        XCTAssertEqual(sent["platform"] as? String, "ios")
        XCTAssertEqual(device.id, 1069479901)
        XCTAssertEqual(device.userId, 1049715920)
        XCTAssertEqual(device.platform, .ios)
        XCTAssertEqual(device.uuid, "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77")
    }

    func testCreateDeviceAuthErrorForAnUntrustedClient() async throws {
        let transport = MockTransport(statusCode: 401, data: Data())
        let account = makeTestAccountClient(transport: transport)

        do {
            _ = try await account.internal.createDevice(req: CreateDeviceRequest(
                name: "Annie's iPhone", platform: .ios, token: "t", uuid: "u"))
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .auth = error else { return XCTFail("Expected .auth, got \(error)") }
            XCTAssertEqual(error.httpStatusCode, 401)
        }
    }

    func testDeviceDecodesALegacyRowWithoutPlatformOrUuid() async throws {
        let legacy = deviceJSON
            .replacingOccurrences(of: #""ios""#, with: "null")
            .replacingOccurrences(of: #""7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77""#, with: "null")
        let transport = MockTransport(statusCode: 200, data: Data(legacy.utf8))
        let account = makeTestAccountClient(transport: transport)

        let device = try await account.internal.device(deviceId: 1069479901)

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "GET")
        XCTAssertEqual(url(transport)?.path, "/999999999/internal/devices/1069479901.json")
        XCTAssertEqual(device.name, "Annie's iPhone")
        XCTAssertNil(device.platform)
        XCTAssertNil(device.uuid)
    }

    func testUpdateDevicePutsOnlyTheMembersGiven() async throws {
        let transport = MockTransport(statusCode: 204, data: Data())
        let account = makeTestAccountClient(transport: transport)

        try await account.internal.updateDevice(deviceId: 1069479901, req: UpdateDeviceRequest(token: "fresh-token"))

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "PUT")
        XCTAssertEqual(url(transport)?.path, "/999999999/internal/devices/1069479901.json")
        XCTAssertEqual(Set(try sentJSON(transport).keys), ["token"])
    }

    func testDeleteDeviceSendsDelete() async throws {
        let transport = MockTransport(statusCode: 204, data: Data())
        let account = makeTestAccountClient(transport: transport)

        try await account.internal.deleteDevice(deviceId: 1069479901)

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "DELETE")
        XCTAssertEqual(url(transport)?.path, "/999999999/internal/devices/1069479901.json")
    }

    func testDeleteDeviceNotFoundForAnotherUsersDevice() async throws {
        let transport = MockTransport(statusCode: 404, data: Data(#"{"error":"Not found"}"#.utf8))
        let account = makeTestAccountClient(transport: transport)

        do {
            try await account.internal.deleteDevice(deviceId: 1069479901)
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .notFound = error else { return XCTFail("Expected .notFound, got \(error)") }
        }
    }

    func testCreateReplyPostsTheContent() async throws {
        let transport = MockTransport(statusCode: 204, data: Data())
        let account = makeTestAccountClient(transport: transport)

        try await account.internal.createReply(recordingId: 1069479400, req: CreateReplyRequest(content: "On my way"))

        XCTAssertEqual(transport.lastRequest?.request.httpMethod, "POST")
        XCTAssertEqual(url(transport)?.path, "/999999999/internal/replies/1069479400.json")
        XCTAssertEqual(try sentJSON(transport) as? [String: String], ["content": "On my way"])
    }

    func testCreateReplyForbiddenInAnArchivedPing() async throws {
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 403, data: Data()))

        do {
            try await account.internal.createReply(recordingId: 1069479400, req: CreateReplyRequest(content: "Still here?"))
            XCTFail("Expected error")
        } catch let error as BasecampError {
            guard case .forbidden = error else { return XCTFail("Expected .forbidden, got \(error)") }
        }
    }
}
