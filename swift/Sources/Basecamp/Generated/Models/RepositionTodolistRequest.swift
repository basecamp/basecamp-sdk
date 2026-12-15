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
    public var parentId: Int?
    public let position: Int32
    public var showCompleted: Bool?

    public init(parentId: Int? = nil, position: Int32, showCompleted: Bool? = nil) {
        self.parentId = parentId
        self.position = position
        self.showCompleted = showCompleted
    }
}
