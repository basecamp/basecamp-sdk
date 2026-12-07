// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore

extension AccountClient {
    public var eventFeed: EventFeedService { service("eventFeed") { EventFeedService(accountClient: self) } }
}
