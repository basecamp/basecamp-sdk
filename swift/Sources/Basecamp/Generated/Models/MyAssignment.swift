// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct MyAssignment: Codable, Sendable {
    public let id: Int
    /// The assignment's web address, to open in Basecamp or a browser.
    public var appUrl: String?
    public var assignees: [MyAssignmentAssignee]?
    public var bucket: MyAssignmentBucket?
    /// The steps on this to-do or card that are part of the same list, such as the
    /// ones assigned to you. Not every step it has. A card can be listed only
    /// because a step on it is yours, so check `assignees` before calling the card
    /// itself yours.
    public var children: [MyAssignment]?
    public var commentsCount: Int32?
    public var completed: Bool?
    /// The assignment's title, as plain text. A to-do's is cut to 100 characters.
    public var content: String?
    public var dueOn: CalendarDate?
    public var hasDescription: Bool?
    public var parent: MyAssignmentParent?
    /// Present on priority items
    public var priorityRecordingId: Int?
    public var startsOn: CalendarDate?
    /// `todo`, `card` or `step`, in lower case: not the `type` a `Recording` has,
    /// such as `Todo` or `Kanban::Card`.
    public var type: String?

    public init(
        id: Int,
        appUrl: String? = nil,
        assignees: [MyAssignmentAssignee]? = nil,
        bucket: MyAssignmentBucket? = nil,
        children: [MyAssignment]? = nil,
        commentsCount: Int32? = nil,
        completed: Bool? = nil,
        content: String? = nil,
        dueOn: CalendarDate? = nil,
        hasDescription: Bool? = nil,
        parent: MyAssignmentParent? = nil,
        priorityRecordingId: Int? = nil,
        startsOn: CalendarDate? = nil,
        type: String? = nil
    ) {
        self.id = id
        self.appUrl = appUrl
        self.assignees = assignees
        self.bucket = bucket
        self.children = children
        self.commentsCount = commentsCount
        self.completed = completed
        self.content = content
        self.dueOn = dueOn
        self.hasDescription = hasDescription
        self.parent = parent
        self.priorityRecordingId = priorityRecordingId
        self.startsOn = startsOn
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.assignees = try container.decodeIfPresent([MyAssignmentAssignee].self, forKey: "assignees")
        self.bucket = try container.decodeIfPresent(MyAssignmentBucket.self, forKey: "bucket")
        self.children = try container.decodeIfPresent([MyAssignment].self, forKey: "children")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.completed = try container.decodeIfPresent(Bool.self, forKey: "completed")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.dueOn = try container.decodeIfPresent(CalendarDate.self, forKey: "dueOn")
        self.hasDescription = try container.decodeIfPresent(Bool.self, forKey: "hasDescription")
        self.parent = try container.decodeIfPresent(MyAssignmentParent.self, forKey: "parent")
        self.priorityRecordingId = try container.decodeIfPresent(Int.self, forKey: "priorityRecordingId")
        self.startsOn = try container.decodeIfPresent(CalendarDate.self, forKey: "startsOn")
        self.type = try container.decodeIfPresent(String.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.assignees, forKey: "assignees")
        try container.encodeIfPresent(self.bucket, forKey: "bucket")
        try container.encodeIfPresent(self.children, forKey: "children")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.completed, forKey: "completed")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.dueOn, forKey: "dueOn")
        try container.encodeIfPresent(self.hasDescription, forKey: "hasDescription")
        try container.encodeIfPresent(self.parent, forKey: "parent")
        try container.encodeIfPresent(self.priorityRecordingId, forKey: "priorityRecordingId")
        try container.encodeIfPresent(self.startsOn, forKey: "startsOn")
        try container.encodeIfPresent(self.type, forKey: "type")
    }
}
