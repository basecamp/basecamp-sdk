// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingCategory
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedRichTextAttachment
@_exported import BasecampSharedTodoBucket

extension AccountClient {
    public var messages: MessagesService { service("messages") { MessagesService(accountClient: self) } }
}
