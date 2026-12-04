// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var todosets: TodosetsService { service("todosets") { TodosetsService(accountClient: self) } }
}
