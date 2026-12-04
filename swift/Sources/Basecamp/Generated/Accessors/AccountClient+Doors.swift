// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var doors: DoorsService { service("doors") { DoorsService(accountClient: self) } }
}
