// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var clientApprovals: ClientApprovalsService { service("clientApprovals") { ClientApprovalsService(accountClient: self) } }
}
