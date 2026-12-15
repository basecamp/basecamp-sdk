// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedCardColumn
@_exported import BasecampSharedCardColumnOnHold
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedTodoBucket

extension AccountClient {
    public var cardColumns: CardColumnsService { service("cardColumns") { CardColumnsService(accountClient: self) } }
}
