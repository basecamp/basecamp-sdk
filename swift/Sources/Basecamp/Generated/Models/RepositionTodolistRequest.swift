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

public struct RepositionTodolistRequest: Codable, Sendable {
    /// The to-do set, or a to-do list, in the same project to move the list under
    /// instead of its current parent. Omitted, the list stays where it is. 422 when
    /// it is neither. An archived list answers 204 too, and nothing moves. For a
    /// to-do list group, the project's to-do set turns the group into a to-do list
    /// of its own.
    public var parentId: Int?
    /// 1-based index among the lists `show_completed` counts, the moved list left out
    public let position: Int32
    /// Which lists `position` counts: true counts every list, completed ones
    /// included. Omitted or false, it counts only incomplete lists. (Omitted on a
    /// request that carries a web session's cookie, it follows that session's "show
    /// completed lists" setting.)
    public var showCompleted: Bool?

    public init(parentId: Int? = nil, position: Int32, showCompleted: Bool? = nil) {
        self.parentId = parentId
        self.position = position
        self.showCompleted = showCompleted
    }
}
