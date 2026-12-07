// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedRecordingBucket
@_exported import BasecampSharedRecordingParent

extension AccountClient {
    public var boosts: BoostsService { service("boosts") { BoostsService(accountClient: self) } }
}
