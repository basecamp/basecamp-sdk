// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct PersonOutOfOffice: Codable, Sendable {
    public var backOnDate: String?
    public var endDate: String?
    public var startDate: String?

    public init(backOnDate: String? = nil, endDate: String? = nil, startDate: String? = nil) {
        self.backOnDate = backOnDate
        self.endDate = endDate
        self.startDate = startDate
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.backOnDate = try container.decodeIfPresent(String.self, forKey: "backOnDate")
        self.endDate = try container.decodeIfPresent(String.self, forKey: "endDate")
        self.startDate = try container.decodeIfPresent(String.self, forKey: "startDate")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.backOnDate, forKey: "backOnDate")
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
    }
}
