// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct PreferencesPayload: Codable, Sendable {
    /// First day of the week: Sunday, Monday, Tuesday, etc.
    public var firstWeekDay: String?
    /// Time display format: twelve_hour or twenty_four_hour
    public var timeFormat: String?
    /// Time zone name. Accepts any valid Rails time zone name (e.g.
    /// "London", "UTC") as well as IANA identifiers (e.g.
    /// "America/Chicago"), which are normalized to the matching
    /// Rails-style name before saving.
    public var timeZoneName: String?

    public init(firstWeekDay: String? = nil, timeFormat: String? = nil, timeZoneName: String? = nil) {
        self.firstWeekDay = firstWeekDay
        self.timeFormat = timeFormat
        self.timeZoneName = timeZoneName
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.firstWeekDay = try container.decodeIfPresent(String.self, forKey: "firstWeekDay")
        self.timeFormat = try container.decodeIfPresent(String.self, forKey: "timeFormat")
        self.timeZoneName = try container.decodeIfPresent(String.self, forKey: "timeZoneName")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.firstWeekDay, forKey: "firstWeekDay")
        try container.encodeIfPresent(self.timeFormat, forKey: "timeFormat")
        try container.encodeIfPresent(self.timeZoneName, forKey: "timeZoneName")
    }
}
