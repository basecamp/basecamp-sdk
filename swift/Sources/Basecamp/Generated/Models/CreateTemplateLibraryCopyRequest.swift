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
    /// Confirm granting destination-project access to people referenced by the template.
    public var addingPeopleConfirmed: Bool?
    /// The container to copy into, for a caller that already holds one: the
    /// project's to-do set for a to-do list template, or its dock for a card
    /// table. A caller who may not edit it gets 404, not 403.
    public var destinationParentId: Int?
    /// The destination project. Basecamp resolves the container from the
    /// template's kind, so a caller naming a project needs to know nothing about
    /// docks or to-do sets. Supply this or destination_parent_id; if both are
    /// sent, destination_parent_id wins.
    public var destinationProjectId: Int?
    /// The to-do list or card table in the library to copy.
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
