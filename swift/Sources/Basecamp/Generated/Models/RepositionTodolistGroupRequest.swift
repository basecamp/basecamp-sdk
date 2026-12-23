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
import BasecampSharedTodo
import BasecampSharedTodoBucket
import BasecampSharedTodolist

public struct RepositionTodolistGroupRequest: Codable, Sendable {
    /// A to-do list in the same project to move the group into instead of the list
    /// that holds it. Omitted, the group stays in its list. 422 when it isn't one.
    /// An archived list answers 204 too, and the group isn't moved.
    public var parentId: Int?
    /// 1-based index among the list's groups
    public let position: Int32

    public init(parentId: Int? = nil, position: Int32) {
        self.parentId = parentId
        self.position = position
    }
}
