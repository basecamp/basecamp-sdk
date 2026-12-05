// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var embeds: EmbedsService { service("embeds") { EmbedsService(accountClient: self) } }
}
