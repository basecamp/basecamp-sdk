// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// A recurring schedule entry's or repeating to-do's pattern, as BC3 renders
/// it: `RecurrenceSchedule#as_json`, which always emits all ten keys. A
/// to-do's reads back with hour and minute 0 and duration null.
///
/// frequency, hour, minute and start_date are always populated. The other six
/// are null when they do not apply: the frequency-gated readers return nil for
/// week_instance, week_interval and month_interval outside their frequencies,
/// days may be null for `every_day` and `every_weekday`, duration is null when
/// the entry has no end, and end_date is null when the entry recurs
/// indefinitely. They are modeled optional and nullable.
public struct RecurrenceSchedule: Codable, Sendable {
    /// How often the entry repeats. An open enum, so an entry whose frequency
    /// BC3 adds later still decodes, keeping the string it arrived as.
    public let frequency: RecurrenceFrequency
    /// Hour of the day the entry starts, in the entry's time zone; 0 for an
    /// all-day entry.
    public let hour: Int32
    /// Minute of the hour the entry starts; 0 for an all-day entry.
    public let minute: Int32
    /// The first occurrence's date, from starts_at.
    public let startDate: CalendarDate
    /// Sorted days: days of the week (0 = Sunday) for the weekly and monthly
    /// frequencies, days of the month for `every_day_of_month` and a
    /// day-based `custom_month`.
    public var days: [Int32]?
    /// Length of each occurrence in seconds, from starts_at and ends_at.
    public var duration: Int32?
    /// The last date the entry can recur on: the recurs_until it was created
    /// with, or null when it recurs indefinitely.
    public var endDate: CalendarDate?
    public var monthInterval: Int32?
    public var weekInstance: Int32?
    public var weekInterval: Int32?

    public init(
        frequency: RecurrenceFrequency,
        hour: Int32,
        minute: Int32,
        startDate: CalendarDate,
        days: [Int32]? = nil,
        duration: Int32? = nil,
        endDate: CalendarDate? = nil,
        monthInterval: Int32? = nil,
        weekInstance: Int32? = nil,
        weekInterval: Int32? = nil
    ) {
        self.frequency = frequency
        self.hour = hour
        self.minute = minute
        self.startDate = startDate
        self.days = days
        self.duration = duration
        self.endDate = endDate
        self.monthInterval = monthInterval
        self.weekInstance = weekInstance
        self.weekInterval = weekInterval
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.frequency = try container.decode(RecurrenceFrequency.self, forKey: "frequency")
        self.hour = try container.decode(Int32.self, forKey: "hour")
        self.minute = try container.decode(Int32.self, forKey: "minute")
        self.startDate = try container.decode(CalendarDate.self, forKey: "startDate")
        self.days = try container.decodeIfPresent([Int32].self, forKey: "days")
        self.duration = try container.decodeIfPresent(Int32.self, forKey: "duration")
        self.endDate = try container.decodeIfPresent(CalendarDate.self, forKey: "endDate")
        self.monthInterval = try container.decodeIfPresent(Int32.self, forKey: "monthInterval")
        self.weekInstance = try container.decodeIfPresent(Int32.self, forKey: "weekInstance")
        self.weekInterval = try container.decodeIfPresent(Int32.self, forKey: "weekInterval")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.frequency, forKey: "frequency")
        try container.encode(self.hour, forKey: "hour")
        try container.encode(self.minute, forKey: "minute")
        try container.encode(self.startDate, forKey: "startDate")
        try container.encodeIfPresent(self.days, forKey: "days")
        try container.encodeIfPresent(self.duration, forKey: "duration")
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.monthInterval, forKey: "monthInterval")
        try container.encodeIfPresent(self.weekInstance, forKey: "weekInstance")
        try container.encodeIfPresent(self.weekInterval, forKey: "weekInterval")
    }
}
