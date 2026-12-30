// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// The recurrence pattern a schedule entry is created with, or that a series
/// takes on from a changed occurrence. ReplaceScheduleEntryOccurrence uses it
/// only with apply_edits_to_future.
///
/// BC3 permits exactly these five keys
/// (`Schedules::Entries::BaseController#base_schedule_entry_params`). The
/// time of day, start date, duration and end date are derived from
/// starts_at, ends_at and recurs_until; they appear only in the response.
///
/// BC3 discards an invalid pattern, or one with fewer than two occurrences
/// before recurs_until, and still answers with success and a non-recurring
/// entry. Check the response's recurrence_schedule.
public struct ScheduleEntryRecurrence: Codable, Sendable {
    public let frequency: RecurrenceFrequency
    /// For `every_day`: up to seven days of the week, 0 (Sunday) through 6
    /// (Saturday); omit to recur every day. For `custom_month` without
    /// week_instance: exactly one day of the month, 1 through 31, required.
    /// Elsewhere days don't shape the schedule: Basecamp replaces them from
    /// starts_at for the weekly frequencies, `every_month`, `every_day_of_month`
    /// and `custom_month` with a week_instance, and keeps but doesn't use them
    /// for `every_weekday` and `every_year`.
    public var days: [Int32]?
    /// For `custom_month`, and required there: repeat every 2 through 12 months.
    public var monthInterval: Int32?
    /// For `every_month` and `custom_month`: the week of the month, 1 through 4,
    /// or -1 for the last week.
    public var weekInstance: Int32?
    /// For `custom_week`, and required there: repeat every 2 through 12 weeks.
    public var weekInterval: Int32?

    public init(
        frequency: RecurrenceFrequency,
        days: [Int32]? = nil,
        monthInterval: Int32? = nil,
        weekInstance: Int32? = nil,
        weekInterval: Int32? = nil
    ) {
        self.frequency = frequency
        self.days = days
        self.monthInterval = monthInterval
        self.weekInstance = weekInstance
        self.weekInterval = weekInterval
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.frequency = try container.decode(RecurrenceFrequency.self, forKey: "frequency")
        self.days = try container.decodeIfPresent([Int32].self, forKey: "days")
        self.monthInterval = try container.decodeIfPresent(Int32.self, forKey: "monthInterval")
        self.weekInstance = try container.decodeIfPresent(Int32.self, forKey: "weekInstance")
        self.weekInterval = try container.decodeIfPresent(Int32.self, forKey: "weekInterval")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.frequency, forKey: "frequency")
        try container.encodeIfPresent(self.days, forKey: "days")
        try container.encodeIfPresent(self.monthInterval, forKey: "monthInterval")
        try container.encodeIfPresent(self.weekInstance, forKey: "weekInstance")
        try container.encodeIfPresent(self.weekInterval, forKey: "weekInterval")
    }
}
