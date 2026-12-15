// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTimelineEvent
import BasecampSharedTodo
import BasecampSharedTodoBucket

public struct UpcomingScheduleEntry: Codable, Sendable {
    public let allDay: Bool
    public let appUrl: String
    public let bucket: UpcomingScheduleBucket
    public let commentsCount: Int32
    public let creator: UpcomingSchedulePerson
    public let endsAt: FlexibleTime
    public let id: Int
    public let parent: UpcomingAssignableParent
    public let participants: [UpcomingSchedulePerson]
    public let recurring: Bool
    public let startsAt: FlexibleTime
    public let status: RecordingStatus
    public let summary: String
    public let type: String
    public let url: String
    public let visibleToClients: Bool
    public var highlighted: Bool?

    public init(
        allDay: Bool,
        appUrl: String,
        bucket: UpcomingScheduleBucket,
        commentsCount: Int32,
        creator: UpcomingSchedulePerson,
        endsAt: FlexibleTime,
        id: Int,
        parent: UpcomingAssignableParent,
        participants: [UpcomingSchedulePerson],
        recurring: Bool,
        startsAt: FlexibleTime,
        status: RecordingStatus,
        summary: String,
        type: String,
        url: String,
        visibleToClients: Bool,
        highlighted: Bool? = nil
    ) {
        self.allDay = allDay
        self.appUrl = appUrl
        self.bucket = bucket
        self.commentsCount = commentsCount
        self.creator = creator
        self.endsAt = endsAt
        self.id = id
        self.parent = parent
        self.participants = participants
        self.recurring = recurring
        self.startsAt = startsAt
        self.status = status
        self.summary = summary
        self.type = type
        self.url = url
        self.visibleToClients = visibleToClients
        self.highlighted = highlighted
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.allDay = try container.decode(Bool.self, forKey: "allDay")
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(UpcomingScheduleBucket.self, forKey: "bucket")
        self.commentsCount = try container.decode(Int32.self, forKey: "commentsCount")
        self.creator = try container.decode(UpcomingSchedulePerson.self, forKey: "creator")
        self.endsAt = try container.decode(FlexibleTime.self, forKey: "endsAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.parent = try container.decode(UpcomingAssignableParent.self, forKey: "parent")
        self.participants = try container.decode([UpcomingSchedulePerson].self, forKey: "participants")
        self.recurring = try container.decode(Bool.self, forKey: "recurring")
        self.startsAt = try container.decode(FlexibleTime.self, forKey: "startsAt")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.summary = try container.decode(String.self, forKey: "summary")
        self.type = try container.decode(String.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.highlighted = try container.decodeIfPresent(Bool.self, forKey: "highlighted")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.allDay, forKey: "allDay")
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.commentsCount, forKey: "commentsCount")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.endsAt, forKey: "endsAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.participants, forKey: "participants")
        try container.encode(self.recurring, forKey: "recurring")
        try container.encode(self.startsAt, forKey: "startsAt")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.summary, forKey: "summary")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.highlighted, forKey: "highlighted")
    }
}
