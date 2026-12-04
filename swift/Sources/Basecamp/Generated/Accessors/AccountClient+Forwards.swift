// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var forwards: ForwardsService { service("forwards") { ForwardsService(accountClient: self) } }
}
