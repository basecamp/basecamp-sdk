// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Out-of-office dates as display strings localized for the viewer, such as
/// `Jan 5`, not ISO dates: bc3 renders them with `l(date, format: :short)`.
public struct PingAutocompletableOutOfOffice: Codable, Sendable {
    public let backOnDate: String
    public let endDate: String
    public let startDate: String

    public init(backOnDate: String, endDate: String, startDate: String) {
        self.backOnDate = backOnDate
        self.endDate = endDate
        self.startDate = startDate
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.backOnDate = try container.decode(String.self, forKey: "backOnDate")
        self.endDate = try container.decode(String.self, forKey: "endDate")
        self.startDate = try container.decode(String.self, forKey: "startDate")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.backOnDate, forKey: "backOnDate")
        try container.encode(self.endDate, forKey: "endDate")
        try container.encode(self.startDate, forKey: "startDate")
    }
}
