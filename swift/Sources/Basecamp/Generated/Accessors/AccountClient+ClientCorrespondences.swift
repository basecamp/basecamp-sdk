// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedRichTextAttachment

extension AccountClient {
    public var clientCorrespondences: ClientCorrespondencesService { service("clientCorrespondences") { ClientCorrespondencesService(accountClient: self) } }
}
