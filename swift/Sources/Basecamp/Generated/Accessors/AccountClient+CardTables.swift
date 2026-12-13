// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedCardColumn
@_exported import BasecampSharedCardColumnOnHold
@_exported import BasecampSharedCardTable
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent
@_exported import BasecampSharedRecordingStatus
@_exported import BasecampSharedRecordingType
@_exported import BasecampSharedTodoBucket
@_exported import BasecampSharedWormhole

extension AccountClient {
    public var cardTables: CardTablesService { service("cardTables") { CardTablesService(accountClient: self) } }
}
