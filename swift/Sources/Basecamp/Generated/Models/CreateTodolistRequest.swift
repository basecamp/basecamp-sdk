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

public struct CreateTodolistRequest: Codable, Sendable {
    public var description: String?
    public let name: String
    public var trackTodolist: Bool?
    public var visibleToClients: Bool?

    public init(
        description: String? = nil,
        name: String,
        trackTodolist: Bool? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.description = description
        self.name = name
        self.trackTodolist = trackTodolist
        self.visibleToClients = visibleToClients
    }
}
