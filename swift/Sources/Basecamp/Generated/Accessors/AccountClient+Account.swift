// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var account: AccountService { service("account") { AccountService(accountClient: self) } }
}
