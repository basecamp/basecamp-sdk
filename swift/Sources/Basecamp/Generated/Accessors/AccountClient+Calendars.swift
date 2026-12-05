// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var calendars: CalendarsService { service("calendars") { CalendarsService(accountClient: self) } }
}
