// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore

extension AccountClient {
    public var attachments: AttachmentsService { service("attachments") { AttachmentsService(accountClient: self) } }
}
