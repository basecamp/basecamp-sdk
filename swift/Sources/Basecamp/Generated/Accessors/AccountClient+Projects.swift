// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampFolders
@_exported import BasecampSharedAdmissionsPolicy
@_exported import BasecampSharedProject

extension AccountClient {
    public var projects: ProjectsService { service("projects") { ProjectsService(accountClient: self) } }
}
