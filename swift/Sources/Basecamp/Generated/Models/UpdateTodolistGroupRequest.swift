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

public struct UpdateTodolistGroupRequest: Codable, Sendable {
    /// The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray, pink or brown, or "" to clear it. Anything else is a 422.
    public let color: String
    /// The group's new name. Omitted, the name and description stay as they are. Sent, it erases the group's description.
    public var name: String?

    public init(color: String, name: String? = nil) {
        self.color = color
        self.name = name
    }
}
