// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore

extension AccountClient {
    public var drafts: DraftsService { service("drafts") { DraftsService(accountClient: self) } }
}
