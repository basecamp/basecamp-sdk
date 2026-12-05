// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var boosts: BoostsService { service("boosts") { BoostsService(accountClient: self) } }
}
