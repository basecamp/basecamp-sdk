// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var campfires: CampfiresService { service("campfires") { CampfiresService(accountClient: self) } }
}
