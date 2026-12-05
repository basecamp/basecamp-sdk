// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore
@_exported import BasecampSharedPerson

extension AccountClient {
    public var pings: PingsService { service("pings") { PingsService(accountClient: self) } }
}
