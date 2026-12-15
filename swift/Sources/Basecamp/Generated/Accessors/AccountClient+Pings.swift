// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson
@_exported import BasecampSharedPingAutocompletable

extension AccountClient {
    public var pings: PingsService { service("pings") { PingsService(accountClient: self) } }
}
