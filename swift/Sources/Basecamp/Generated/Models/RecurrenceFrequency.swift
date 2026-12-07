// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// How often a recurring schedule entry repeats: the nine values BC3's
/// `RecurrenceSchedule` validates frequency against.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct RecurrenceFrequency: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `every_day`
    public static let everyDay = RecurrenceFrequency(rawValue: "every_day")
    /// `every_weekday`
    public static let everyWeekday = RecurrenceFrequency(rawValue: "every_weekday")
    /// `every_week`
    public static let everyWeek = RecurrenceFrequency(rawValue: "every_week")
    /// `every_other_week`
    public static let everyOtherWeek = RecurrenceFrequency(rawValue: "every_other_week")
    /// `every_month`
    public static let everyMonth = RecurrenceFrequency(rawValue: "every_month")
    /// `every_day_of_month`
    public static let everyDayOfMonth = RecurrenceFrequency(rawValue: "every_day_of_month")
    /// `every_year`
    public static let everyYear = RecurrenceFrequency(rawValue: "every_year")
    /// `custom_week`
    public static let customWeek = RecurrenceFrequency(rawValue: "custom_week")
    /// `custom_month`
    public static let customMonth = RecurrenceFrequency(rawValue: "custom_month")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [RecurrenceFrequency] = [
        .everyDay,
        .everyWeekday,
        .everyWeek,
        .everyOtherWeek,
        .everyMonth,
        .everyDayOfMonth,
        .everyYear,
        .customWeek,
        .customMonth,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "every_day", "every_weekday", "every_week", "every_other_week", "every_month", "every_day_of_month", "every_year", "custom_week", "custom_month": return true
        default: return false
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { !isKnown }

    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
