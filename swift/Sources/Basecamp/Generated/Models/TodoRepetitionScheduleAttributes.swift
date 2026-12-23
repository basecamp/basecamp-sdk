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

/// How a to-do repeats, as written on create and replace. BC3 permits exactly
/// `schedule` and `repeats_until` (`TodosController#new_todo`). Basecamp
/// derives the start date and time of day from the to-do's dates, and the
/// days for every frequency but `every_day` and a `custom_month` without a
/// week_instance, which take them from `schedule.days`. What it derives reads
/// back in repetition_schedule rather than being written here.
public struct TodoRepetitionScheduleAttributes: Codable, Sendable {
    public let schedule: TodoRepetitionPattern
    /// The last date the to-do can repeat on, as `YYYY-MM-DD`. Omit it to
    /// repeat indefinitely. Reads back as repetition_schedule.end_date.
    public var repeatsUntil: String?

    public init(schedule: TodoRepetitionPattern, repeatsUntil: String? = nil) {
        self.schedule = schedule
        self.repeatsUntil = repeatsUntil
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.schedule = try container.decode(TodoRepetitionPattern.self, forKey: "schedule")
        self.repeatsUntil = try container.decodeIfPresent(String.self, forKey: "repeatsUntil")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.schedule, forKey: "schedule")
        try container.encodeIfPresent(self.repeatsUntil, forKey: "repeatsUntil")
    }
}
