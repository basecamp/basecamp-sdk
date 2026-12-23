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

public struct UpdateTodolistOrGroupRequest: Codable, Sendable {
    /// Description (rich text HTML) - writable for a todolist group as well as a todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's update does when it is unset; the SDK's replace sends "" for an unset one, clearing it
    public var description: String?
    /// Name - presence-validated server-side, so an empty one is a 422. Required on replace; an update that omits it keeps the name
    public let name: String
    /// true plots the list on the project's hill chart, false takes it off, and
    /// omitting it leaves the list as it is. Write-only: no response says whether
    /// a list is tracked. Ignored for a group, and where there is no hill chart or
    /// one the caller can't change.
    public var trackTodolist: Bool?

    public init(description: String? = nil, name: String, trackTodolist: Bool? = nil) {
        self.description = description
        self.name = name
        self.trackTodolist = trackTodolist
    }
}
