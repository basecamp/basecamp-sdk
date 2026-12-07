// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedDoorService
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingStatus

extension AccountClient {
    public var doors: DoorsService { service("doors") { DoorsService(accountClient: self) } }
}
