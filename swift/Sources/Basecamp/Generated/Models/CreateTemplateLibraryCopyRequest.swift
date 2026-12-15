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

public struct CreateTemplateLibraryCopyRequest: Codable, Sendable {
    public var addingPeopleConfirmed: Bool?
    public var destinationParentId: Int?
    public var destinationProjectId: Int?
    public let templateRecordingId: Int

    public init(
        addingPeopleConfirmed: Bool? = nil,
        destinationParentId: Int? = nil,
        destinationProjectId: Int? = nil,
        templateRecordingId: Int
    ) {
        self.addingPeopleConfirmed = addingPeopleConfirmed
        self.destinationParentId = destinationParentId
        self.destinationProjectId = destinationProjectId
        self.templateRecordingId = templateRecordingId
    }
}
