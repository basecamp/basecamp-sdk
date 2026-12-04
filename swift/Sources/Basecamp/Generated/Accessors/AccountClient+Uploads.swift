// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var uploads: UploadsService { service("uploads") { UploadsService(accountClient: self) } }
}
