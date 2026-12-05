// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var checkins: CheckinsService { service("checkins") { CheckinsService(accountClient: self) } }
}
