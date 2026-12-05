// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var todolistGroups: TodolistGroupsService { service("todolistGroups") { TodolistGroupsService(accountClient: self) } }
}
