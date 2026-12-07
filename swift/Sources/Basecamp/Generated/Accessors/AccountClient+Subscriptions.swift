// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedPerson

extension AccountClient {
    public var subscriptions: SubscriptionsService { service("subscriptions") { SubscriptionsService(accountClient: self) } }
}
