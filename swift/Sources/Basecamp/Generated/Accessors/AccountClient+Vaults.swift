// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var vaults: VaultsService { service("vaults") { VaultsService(accountClient: self) } }
}
