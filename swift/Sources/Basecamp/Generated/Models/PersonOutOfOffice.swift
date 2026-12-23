// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The days a person is away, as short display strings (`"Sep 01"`), with no
/// year. They are not ISO 8601 dates, whatever BC3's people docs say: BC3
/// renders them with `l(date, format: :short)`. Show them as they are.
/// `GetOutOfOffice` answers ISO 8601, but only for yourself or someone whose
/// dates you may edit; for anyone else it is a 403.
public struct PersonOutOfOffice: Codable, Sendable {
    /// First day back: the day after `end_date`.
    public var backOnDate: String?
    /// Last day away.
    public var endDate: String?
    /// First day away.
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
