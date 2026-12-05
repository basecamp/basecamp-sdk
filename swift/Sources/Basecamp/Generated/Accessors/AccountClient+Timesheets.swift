// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var timesheets: TimesheetsService { service("timesheets") { TimesheetsService(accountClient: self) } }
}
