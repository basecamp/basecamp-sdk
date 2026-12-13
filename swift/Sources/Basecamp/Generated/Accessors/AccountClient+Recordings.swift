// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedDoorService
@_exported import BasecampSharedFilingStatus
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecording
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingCategory
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedRichTextAttachment

extension AccountClient {
    public var recordings: RecordingsService { service("recordings") { RecordingsService(accountClient: self) } }
}
