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
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket

/// The pattern of a to-do's repetition: the five keys BC3 permits under
/// `repetition_schedule_attributes[schedule]`.
public struct TodoRepetitionPattern: Codable, Sendable {
    /// How often the to-do repeats, or "" to stop it repeating. An open enum,
    /// so the blank stop value is a string the type still carries.
    public let frequency: RecurrenceFrequency
    /// For `custom_month` without week_instance, and required there: the one
    /// day of the month it repeats on, 1 through 31. For `every_day`: the
    /// weekdays it repeats on, 0 (Sunday) through 6. Basecamp sets the days
    /// itself from the to-do's date for the weekly frequencies, `every_month`,
    /// `every_day_of_month` and a `custom_month` with a week_instance.
    public var days: [Int32]?
    /// For `custom_month`, and required there: repeat every 2 through 12 months.
    public var monthInterval: Int32?
    /// For `every_month` (1 when omitted) and `custom_month`: the week of the
    /// month, 1 through 4, or -1 for the last, to repeat on that week's weekday
    /// of the start date.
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
