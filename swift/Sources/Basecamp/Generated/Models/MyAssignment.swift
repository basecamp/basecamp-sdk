// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct MyAssignment: Codable, Sendable {
    /// The assignment's web address, to open in Basecamp or a browser.
    public let appUrl: String
    public let assignees: [MyAssignmentAssignee]
    public let bucket: MyAssignmentBucket
    /// The steps on this to-do or card that are part of the same list, such as the
    /// ones assigned to you. Not every step it has. A card can be listed only
    /// because a step on it is yours, so check `assignees` before calling the card
    /// itself yours.
    public let children: [MyAssignment]
    public let commentsCount: Int32
    public let completed: Bool
    /// The assignment's title, as plain text. A to-do's is cut to 100 characters.
    public let content: String
    public let hasDescription: Bool
    public let id: Int
    public let parent: MyAssignmentParent
    /// `todo`, `card` or `step`, in lower case: not the `type` a `Recording` has,
    /// such as `Todo` or `Kanban::Card`.
    public let type: String
    public var dueOn: CalendarDate?
    /// Present on priority items
    public var priorityRecordingId: Int?
    public var startsOn: CalendarDate?

    public init(
        appUrl: String,
        assignees: [MyAssignmentAssignee],
        bucket: MyAssignmentBucket,
        children: [MyAssignment],
        commentsCount: Int32,
        completed: Bool,
        content: String,
        hasDescription: Bool,
        id: Int,
        parent: MyAssignmentParent,
        type: String,
        dueOn: CalendarDate? = nil,
        priorityRecordingId: Int? = nil,
        startsOn: CalendarDate? = nil
    ) {
        self.appUrl = appUrl
        self.assignees = assignees
        self.bucket = bucket
        self.children = children
        self.commentsCount = commentsCount
        self.completed = completed
        self.content = content
        self.hasDescription = hasDescription
        self.id = id
        self.parent = parent
        self.type = type
        self.dueOn = dueOn
        self.priorityRecordingId = priorityRecordingId
        self.startsOn = startsOn
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.assignees = try container.decode([MyAssignmentAssignee].self, forKey: "assignees")
        self.bucket = try container.decode(MyAssignmentBucket.self, forKey: "bucket")
        self.children = try container.decode([MyAssignment].self, forKey: "children")
        self.commentsCount = try container.decode(Int32.self, forKey: "commentsCount")
        self.completed = try container.decode(Bool.self, forKey: "completed")
        self.content = try container.decode(String.self, forKey: "content")
        self.hasDescription = try container.decode(Bool.self, forKey: "hasDescription")
        self.id = try container.decode(Int.self, forKey: "id")
        self.parent = try container.decode(MyAssignmentParent.self, forKey: "parent")
        self.type = try container.decode(String.self, forKey: "type")
        self.dueOn = try container.decodeIfPresent(CalendarDate.self, forKey: "dueOn")
        self.priorityRecordingId = try container.decodeIfPresent(Int.self, forKey: "priorityRecordingId")
        self.startsOn = try container.decodeIfPresent(CalendarDate.self, forKey: "startsOn")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.assignees, forKey: "assignees")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.children, forKey: "children")
        try container.encode(self.commentsCount, forKey: "commentsCount")
        try container.encode(self.completed, forKey: "completed")
        try container.encode(self.content, forKey: "content")
        try container.encode(self.hasDescription, forKey: "hasDescription")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.type, forKey: "type")
        try container.encodeIfPresent(self.dueOn, forKey: "dueOn")
        try container.encodeIfPresent(self.priorityRecordingId, forKey: "priorityRecordingId")
        try container.encodeIfPresent(self.startsOn, forKey: "startsOn")
    }
}
