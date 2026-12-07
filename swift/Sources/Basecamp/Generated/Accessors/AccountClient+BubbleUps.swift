// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore

extension AccountClient {
    public var bubbleUps: BubbleUpsService { service("bubbleUps") { BubbleUpsService(accountClient: self) } }
}
