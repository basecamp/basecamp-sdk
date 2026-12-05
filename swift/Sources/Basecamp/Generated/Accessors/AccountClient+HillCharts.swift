// @generated from OpenAPI spec — do not edit directly
import Foundation
@_exported import BasecampCore

extension AccountClient {
    public var hillCharts: HillChartsService { service("hillCharts") { HillChartsService(accountClient: self) } }
}
