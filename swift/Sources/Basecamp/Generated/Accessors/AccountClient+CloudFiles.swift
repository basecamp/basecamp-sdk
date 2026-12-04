// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var cloudFiles: CloudFilesService { service("cloudFiles") { CloudFilesService(accountClient: self) } }
}
