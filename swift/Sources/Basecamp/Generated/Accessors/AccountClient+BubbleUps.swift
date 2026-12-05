// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var bubbleUps: BubbleUpsService { service("bubbleUps") { BubbleUpsService(accountClient: self) } }
}
