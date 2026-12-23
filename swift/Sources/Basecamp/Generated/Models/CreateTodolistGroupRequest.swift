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

public struct CreateTodolistGroupRequest: Codable, Sendable {
    /// The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Anything else is a 422.
    public var color: String?
    public let name: String

    public init(color: String? = nil, name: String) {
        self.color = color
        self.name = name
    }
}
