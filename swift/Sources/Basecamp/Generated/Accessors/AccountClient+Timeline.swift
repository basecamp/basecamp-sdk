// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedRichTextAttachment
@_exported import BasecampSharedTimelineEvent
@_exported import BasecampSharedTodoBucket

extension AccountClient {
    public var timeline: TimelineService { service("timeline") { TimelineService(accountClient: self) } }
}
