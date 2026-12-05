// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var recordings: RecordingsService { service("recordings") { RecordingsService(accountClient: self) } }
}
