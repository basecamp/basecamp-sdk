// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var cardTables: CardTablesService { service("cardTables") { CardTablesService(accountClient: self) } }
}
