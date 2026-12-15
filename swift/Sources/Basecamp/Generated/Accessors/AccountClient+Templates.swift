// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedAdmissionsPolicy
@_exported import BasecampSharedCardColumn
@_exported import BasecampSharedCardColumnOnHold
@_exported import BasecampSharedCardTable
@_exported import BasecampSharedDoorService
@_exported import BasecampSharedFilingStatus
@_exported import BasecampSharedPerson
@_exported import BasecampSharedProject
@_exported import BasecampSharedRecording
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingCategory
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedRecurrenceSchedule
@_exported import BasecampSharedRichTextAttachment
@_exported import BasecampSharedSubtask
@_exported import BasecampSharedTodo
@_exported import BasecampSharedTodoBucket
@_exported import BasecampSharedTodolist
@_exported import BasecampSharedWormhole

extension AccountClient {
    public var templates: TemplatesService { service("templates") { TemplatesService(accountClient: self) } }
}
