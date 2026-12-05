// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore
@_exported import BasecampSharedProject

extension AccountClient {
    public var folders: FoldersService { service("folders") { FoldersService(accountClient: self) } }
}
