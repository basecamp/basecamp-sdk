// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var lineup: LineupService { service("lineup") { LineupService(accountClient: self) } }
}
