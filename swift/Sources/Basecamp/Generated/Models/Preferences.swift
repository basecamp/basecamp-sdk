// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct Preferences: Codable, Sendable {
    public var appUrl: String?
    public var firstWeekDay: String?
    public var timeFormat: String?
    /// Returned as a Rails-style name (e.g. "Central Time (US & Canada)").
    public var timeZoneName: String?
    public var url: String?

    public init(
        appUrl: String? = nil,
        firstWeekDay: String? = nil,
        timeFormat: String? = nil,
        timeZoneName: String? = nil,
        url: String? = nil
    ) {
        self.appUrl = appUrl
        self.firstWeekDay = firstWeekDay
        self.timeFormat = timeFormat
        self.timeZoneName = timeZoneName
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.firstWeekDay = try container.decodeIfPresent(String.self, forKey: "firstWeekDay")
        self.timeFormat = try container.decodeIfPresent(String.self, forKey: "timeFormat")
        self.timeZoneName = try container.decodeIfPresent(String.self, forKey: "timeZoneName")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.firstWeekDay, forKey: "firstWeekDay")
        try container.encodeIfPresent(self.timeFormat, forKey: "timeFormat")
        try container.encodeIfPresent(self.timeZoneName, forKey: "timeZoneName")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
