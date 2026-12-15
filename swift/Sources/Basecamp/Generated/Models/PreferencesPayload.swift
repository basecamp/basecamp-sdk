// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct PreferencesPayload: Codable, Sendable {
    public var firstWeekDay: String?
    public var timeFormat: String?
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
