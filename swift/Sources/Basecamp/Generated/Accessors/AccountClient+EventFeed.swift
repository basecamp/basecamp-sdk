// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var eventFeed: EventFeedService { service("eventFeed") { EventFeedService(accountClient: self) } }
}
