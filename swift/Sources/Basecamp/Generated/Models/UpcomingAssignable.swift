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

public struct UpcomingAssignable: Codable, Sendable {
    public let appUrl: String
    public let assignees: [UpcomingSchedulePerson]
    public let bucket: UpcomingScheduleBucket
    public let commentsCount: Int32
    public let completed: Bool
    public let completionUrl: String
    public let content: String
    public let id: Int
    public let parent: UpcomingAssignableParent
    public let repeating: Bool
    public let status: RecordingStatus
    public let type: String
    public let url: String
    public let visibleToClients: Bool
    public var completion: UpcomingAssignableCompletion?
    public var dueOn: CalendarDate?
    public var startsOn: CalendarDate?

    public init(
        appUrl: String,
        assignees: [UpcomingSchedulePerson],
        bucket: UpcomingScheduleBucket,
        commentsCount: Int32,
        completed: Bool,
        completionUrl: String,
        content: String,
        id: Int,
        parent: UpcomingAssignableParent,
        repeating: Bool,
        status: RecordingStatus,
        type: String,
        url: String,
        visibleToClients: Bool,
        completion: UpcomingAssignableCompletion? = nil,
        dueOn: CalendarDate? = nil,
        startsOn: CalendarDate? = nil
    ) {
        self.appUrl = appUrl
        self.assignees = assignees
        self.bucket = bucket
        self.commentsCount = commentsCount
        self.completed = completed
        self.completionUrl = completionUrl
        self.content = content
        self.id = id
        self.parent = parent
        self.repeating = repeating
        self.status = status
        self.type = type
        self.url = url
        self.visibleToClients = visibleToClients
        self.completion = completion
        self.dueOn = dueOn
        self.startsOn = startsOn
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.assignees = try container.decode([UpcomingSchedulePerson].self, forKey: "assignees")
        self.bucket = try container.decode(UpcomingScheduleBucket.self, forKey: "bucket")
        self.commentsCount = try container.decode(Int32.self, forKey: "commentsCount")
        self.completed = try container.decode(Bool.self, forKey: "completed")
        self.completionUrl = try container.decode(String.self, forKey: "completionUrl")
        self.content = try container.decode(String.self, forKey: "content")
        self.id = try container.decode(Int.self, forKey: "id")
        self.parent = try container.decode(UpcomingAssignableParent.self, forKey: "parent")
        self.repeating = try container.decode(Bool.self, forKey: "repeating")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.type = try container.decode(String.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.completion = try container.decodeIfPresent(UpcomingAssignableCompletion.self, forKey: "completion")
        self.dueOn = try container.decodeIfPresent(CalendarDate.self, forKey: "dueOn")
        self.startsOn = try container.decodeIfPresent(CalendarDate.self, forKey: "startsOn")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.assignees, forKey: "assignees")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.commentsCount, forKey: "commentsCount")
        try container.encode(self.completed, forKey: "completed")
        try container.encode(self.completionUrl, forKey: "completionUrl")
        try container.encode(self.content, forKey: "content")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.repeating, forKey: "repeating")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.completion, forKey: "completion")
        try container.encodeIfPresent(self.dueOn, forKey: "dueOn")
        try container.encodeIfPresent(self.startsOn, forKey: "startsOn")
    }
}
