// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

/// When out of office is not enabled, `enabled` is `false` and
/// `start_date`, `end_date`, and `back_on_date` are omitted.
public struct OutOfOffice: Codable, Sendable {
    /// First working day after the out-of-office window ends.
    /// Omitted when out of office is not enabled.
    public var backOnDate: CalendarDate?
    public var enabled: Bool?
    public var endDate: CalendarDate?
    public var ongoing: Bool?
    public var person: OutOfOfficePerson?
    public var startDate: CalendarDate?

    public init(
        backOnDate: CalendarDate? = nil,
        enabled: Bool? = nil,
        endDate: CalendarDate? = nil,
        ongoing: Bool? = nil,
        person: OutOfOfficePerson? = nil,
        startDate: CalendarDate? = nil
    ) {
        self.backOnDate = backOnDate
        self.enabled = enabled
        self.endDate = endDate
        self.ongoing = ongoing
        self.person = person
        self.startDate = startDate
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.backOnDate = try container.decodeIfPresent(CalendarDate.self, forKey: "backOnDate")
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: "enabled")
        self.endDate = try container.decodeIfPresent(CalendarDate.self, forKey: "endDate")
        self.ongoing = try container.decodeIfPresent(Bool.self, forKey: "ongoing")
        self.person = try container.decodeIfPresent(OutOfOfficePerson.self, forKey: "person")
        self.startDate = try container.decodeIfPresent(CalendarDate.self, forKey: "startDate")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.backOnDate, forKey: "backOnDate")
        try container.encodeIfPresent(self.enabled, forKey: "enabled")
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.ongoing, forKey: "ongoing")
        try container.encodeIfPresent(self.person, forKey: "person")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
    }
}
