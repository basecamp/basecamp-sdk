// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore
@_exported import BasecampMyAssignments
@_exported import BasecampPings

extension AccountClient {
    public var `internal`: InternalService { service("internal") { InternalService(accountClient: self) } }
}
