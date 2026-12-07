// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedMessageType

extension AccountClient {
    public var messageTypes: MessageTypesService { service("messageTypes") { MessageTypesService(accountClient: self) } }
}
