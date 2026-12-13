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
    public var copyAssignments: Bool?
    public var copyComments: Bool?
    public var moveCardsToTriage: Bool?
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
