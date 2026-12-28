// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

/// A time zone to offer the current user in place of the one Basecamp has.
public struct TimeZoneSuggestion: Codable, Sendable {
    /// The zone Basecamp uses now, to show.
    public let currentTimeZoneLabel: String
    /// The offered zone, to show.
    public let timeZoneLabel: String
    /// The zone to offer, as UpdateMyPreferences takes it.
    public let timeZoneName: String
    /// How many seconds apart the clocks will then be. Null when they differ
    /// already.
    public var difference: Int32?
    /// The day the two clocks part, on the device's calendar. Null when they
    /// differ already.
    public var partsOn: CalendarDate?

    public init(
        currentTimeZoneLabel: String,
        timeZoneLabel: String,
        timeZoneName: String,
        difference: Int32? = nil,
        partsOn: CalendarDate? = nil
    ) {
        self.currentTimeZoneLabel = currentTimeZoneLabel
        self.timeZoneLabel = timeZoneLabel
        self.timeZoneName = timeZoneName
        self.difference = difference
        self.partsOn = partsOn
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.currentTimeZoneLabel = try container.decode(String.self, forKey: "currentTimeZoneLabel")
        self.timeZoneLabel = try container.decode(String.self, forKey: "timeZoneLabel")
        self.timeZoneName = try container.decode(String.self, forKey: "timeZoneName")
        self.difference = try container.decodeIfPresent(Int32.self, forKey: "difference")
        self.partsOn = try container.decodeIfPresent(CalendarDate.self, forKey: "partsOn")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.currentTimeZoneLabel, forKey: "currentTimeZoneLabel")
        try container.encode(self.timeZoneLabel, forKey: "timeZoneLabel")
        try container.encode(self.timeZoneName, forKey: "timeZoneName")
        try container.encodeIfPresent(self.difference, forKey: "difference")
        try container.encodeIfPresent(self.partsOn, forKey: "partsOn")
    }
}
