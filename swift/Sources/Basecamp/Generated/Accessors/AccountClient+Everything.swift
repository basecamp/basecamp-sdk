// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedCard
@_exported import BasecampSharedDoorService
@_exported import BasecampSharedPerson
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

extension AccountClient {
    public var everything: EverythingService { service("everything") { EverythingService(accountClient: self) } }
}
