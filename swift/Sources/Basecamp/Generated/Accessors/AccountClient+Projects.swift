// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore
@_exported import BasecampFolders

extension AccountClient {
    public var projects: ProjectsService { service("projects") { ProjectsService(accountClient: self) } }
}
