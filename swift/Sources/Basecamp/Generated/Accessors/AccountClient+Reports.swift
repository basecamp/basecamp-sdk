// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedRecurrenceSchedule
@_exported import BasecampSharedRichTextAttachment
@_exported import BasecampSharedSubtask
@_exported import BasecampSharedTimelineEvent
@_exported import BasecampSharedTodo
@_exported import BasecampSharedTodoBucket

extension AccountClient {
    public var reports: ReportsService { service("reports") { ReportsService(accountClient: self) } }
}
