// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var wormholes: WormholesService { service("wormholes") { WormholesService(accountClient: self) } }
}
