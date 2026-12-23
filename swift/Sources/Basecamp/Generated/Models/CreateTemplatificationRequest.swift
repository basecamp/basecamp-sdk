// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedAdmissionsPolicy
import BasecampSharedCardColumn
import BasecampSharedCardColumnOnHold
import BasecampSharedCardTable
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedProject
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket
import BasecampSharedTodolist
import BasecampSharedWormhole

public struct CreateTemplatificationRequest: Codable, Sendable {
    /// Carry assignees and the people involved across, adding them to the library
    /// if they are not already there.
    public var copyAssignments: Bool?
    /// Carry the comments across.
    public var copyComments: Bool?
    /// Gather the cards into Triage. Card tables only, and ignored otherwise.
    public var moveCardsToTriage: Bool?
    /// What to call the template. Defaults to the source recording's own title.
    public var templateName: String?

    public init(
        copyAssignments: Bool? = nil,
        copyComments: Bool? = nil,
        moveCardsToTriage: Bool? = nil,
        templateName: String? = nil
    ) {
        self.copyAssignments = copyAssignments
        self.copyComments = copyComments
        self.moveCardsToTriage = moveCardsToTriage
        self.templateName = templateName
    }
}
