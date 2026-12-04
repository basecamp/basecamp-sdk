// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct MyAssignment: Codable, Sendable {
    public let id: Int
    public var appUrl: String?
    public var assignees: [MyAssignmentAssignee]?
    public var bucket: MyAssignmentBucket?
    public var children: [MyAssignment]?
    public var commentsCount: Int32?
    public var completed: Bool?
    public var content: String?
    public var dueOn: CalendarDate?
    public var hasDescription: Bool?
    public var parent: MyAssignmentParent?
    public var priorityRecordingId: Int?
    public var startsOn: CalendarDate?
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
}
