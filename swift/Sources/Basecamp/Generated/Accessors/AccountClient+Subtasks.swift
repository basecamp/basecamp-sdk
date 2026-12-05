// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var subtasks: SubtasksService { service("subtasks") { SubtasksService(accountClient: self) } }
}
