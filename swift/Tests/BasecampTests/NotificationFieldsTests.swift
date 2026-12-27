import XCTest

@testable import Basecamp
@testable import BasecampSDKCore

/// The reading and ping fields bc3 serves on the Hey! menu, read through the
/// shared `spec/fixtures/my_notifications/get.json`, and `time_zone_name` on a
/// schedule entry create.
final class NotificationFieldsTests: XCTestCase {

    private func fixture(_ path: String) throws -> Data {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try Data(contentsOf: repoRoot.appendingPathComponent("spec/fixtures/\(path)"))
    }

    func testReadsIconTypeAndAPingsAvatarUrl() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("my_notifications/get.json"))
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.myNotifications.myNotifications()
        let unreads = result.unreads
        XCTAssertEqual(unreads.count, 4)
        let (message, event, direct, group) = (unreads[0], unreads[1], unreads[2], unreads[3])

        XCTAssertEqual(message.iconType, "message")
        XCTAssertNil(message.avatarUrl)
        XCTAssertEqual(event.type, "Event")
        XCTAssertEqual(event.iconType, "todo_scheduled")
        XCTAssertEqual(direct.iconType, "chat")
        XCTAssertEqual(direct.named, false)
        XCTAssertNotNil(direct.avatarUrl)
        XCTAssertEqual(direct.avatarUrl, direct.participants?.first?.avatarUrl)
        XCTAssertEqual(group.named, true)
        XCTAssertNotNil(group.avatarUrl)
        XCTAssertEqual(group.avatarUrl, group.imageUrl)
        XCTAssertEqual(group.participants?.count, 2)
        XCTAssertEqual(result.bubbleUps.first?.iconType, "message")
    }

    func testReadsALinkAnnouncementsExternalUrl() async throws {
        let data = try fixture("my_notifications/get.json")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let list = try JSONSerialization.data(withJSONObject: XCTUnwrap(body["bubble_ups"]))

        let menu = try await makeTestAccountClient(transport: MockTransport(statusCode: 200, data: data))
            .myNotifications.myNotifications()
        let page = try await makeTestAccountClient(transport: MockTransport(statusCode: 200, data: list))
            .myNotifications.bubbleUps()

        for items in [menu.bubbleUps, Array(page)] {
            XCTAssertEqual(items.count, 2)
            XCTAssertEqual(items[1].type, "Bulletin")
            XCTAssertEqual(items[1].externalUrl, "https://37signals.com/")
            XCTAssertNil(items[0].externalUrl)
        }
    }

    /// An announcement's sender is built into Basecamp, and its id is a word.
    func testReadsAnAnnouncementFromASenderWithAWordForAnId() async throws {
        let fixture = String(decoding: try fixture("my_notifications/get.json"), as: UTF8.self)
        let body = fixture.replacingOccurrences(of: "\"id\": 0,", with: "\"id\": \"bulletins\",")
        XCTAssertNotEqual(body, fixture)
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 200, data: Data(body.utf8)))

        let menu = try await account.myNotifications.myNotifications()
        let announcement = try XCTUnwrap(menu.bubbleUps.last)
        XCTAssertEqual(announcement.creator.id, 0)
        XCTAssertEqual(announcement.creator.systemLabel, "bulletins")
        XCTAssertEqual(announcement.creator.name, "Basecamp")
    }

    func testReadsACalendarWithNoColor() async throws {
        let calendar = """
            {"id":1,"type":"Calendar","name":"Honcho","color":null,"created_at":"2026-05-28T17:22:22Z",
            "updated_at":"2026-05-28T17:22:22Z","url":"u","app_url":"a","schedule_url":"s"}
            """
        let account = makeTestAccountClient(transport: MockTransport(statusCode: 200, data: Data(calendar.utf8)))

        let color = try await account.calendars.getCalendar(calendarId: 1).color
        XCTAssertNil(color)
    }

    func testReadsWhatBasecampSendsOnAPreviewableAttachment() async throws {
        let transport = MockTransport(statusCode: 200, data: try fixture("my_notifications/get.json"))
        let account = makeTestAccountClient(transport: transport)

        let result = try await account.myNotifications.myNotifications()
        let attachments = try XCTUnwrap(result.unreads.first?.previewableAttachments)
        XCTAssertEqual(attachments.count, 2)
        let (logo, video) = (attachments[0], attachments[1])

        let key = "c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff"
        XCTAssertEqual(logo.caption, "The new logo")
        XCTAssertEqual(logo.byteSize, 1281)
        XCTAssertEqual(
            logo.downloadUrl, "https://3.basecampapi.com/195539477/blobs/\(key)/download/company-logo.png")
        XCTAssertEqual(logo.previewUrl, "https://preview.3.basecamp.com/195539477/blobs/\(key)/previews/full")
        XCTAssertEqual(logo.thumbnailUrl, "https://preview.3.basecamp.com/195539477/blobs/\(key)/previews/card")
        XCTAssertEqual(logo.previewable, true)
        XCTAssertNil(logo.processingPreview)
        let sgid = try XCTUnwrap(logo.sgid)
        XCTAssertEqual(logo.attachableSgid, sgid)
        XCTAssertEqual(logo.statusUrl, "https://upload.3.basecamp.com/195539477/attachments/\(sgid).json")
        XCTAssertEqual(logo.key, key)
        XCTAssertNil(video.caption)
        XCTAssertEqual(video.processingPreview, true)
    }

    func testCreateSendsTimeZoneNameOnlyWhenSet() async throws {
        let transport = MockTransport(statusCode: 201, data: try fixture("schedules/entry_get.json"))
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.schedules.createEntry(
            scheduleId: 1069479338,
            req: CreateScheduleEntryRequest(
                endsAt: "2026-03-02T15:15:00Z",
                recurrenceSchedule: ScheduleEntryRecurrence(frequency: .everyWeek),
                startsAt: "2026-03-02T15:00:00Z",
                summary: "Standup",
                timeZoneName: "America/Chicago"))
        let withZone = try JSONSerialization.jsonObject(
            with: XCTUnwrap(transport.lastRequest?.request.httpBody)) as? [String: Any]
        XCTAssertEqual(withZone?["time_zone_name"] as? String, "America/Chicago")

        _ = try await account.schedules.createEntry(
            scheduleId: 1069479338,
            req: CreateScheduleEntryRequest(
                endsAt: "2026-03-02T15:15:00Z", startsAt: "2026-03-02T15:00:00Z", summary: "Standup"))
        let withoutZone = try JSONSerialization.jsonObject(
            with: XCTUnwrap(transport.lastRequest?.request.httpBody)) as? [String: Any]
        XCTAssertNil(withoutZone?["time_zone_name"])
    }
}
