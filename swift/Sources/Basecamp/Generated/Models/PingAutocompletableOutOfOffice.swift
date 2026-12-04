// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct PingAutocompletableOutOfOffice: Codable, Sendable {
    public let backOnDate: String
    public let endDate: String
    public let startDate: String

    public init(backOnDate: String, endDate: String, startDate: String) {
        self.backOnDate = backOnDate
        self.endDate = endDate
        self.startDate = startDate
    }
}
