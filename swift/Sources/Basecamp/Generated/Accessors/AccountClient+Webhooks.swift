// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var webhooks: WebhooksService { service("webhooks") { WebhooksService(accountClient: self) } }
}
