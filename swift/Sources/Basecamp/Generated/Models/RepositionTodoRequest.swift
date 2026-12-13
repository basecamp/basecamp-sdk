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

public struct RepositionTodoRequest: Codable, Sendable {
    public var parentId: Int?
    public let position: Int32

    public init(parentId: Int? = nil, position: Int32) {
        self.parentId = parentId
        self.position = position
    }
}
