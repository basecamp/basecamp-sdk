// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampSDKCore
@_exported import BasecampSharedEventDetails
@_exported import BasecampSharedPerson

extension AccountClient {
    public var events: EventsService { service("events") { EventsService(accountClient: self) } }
}
