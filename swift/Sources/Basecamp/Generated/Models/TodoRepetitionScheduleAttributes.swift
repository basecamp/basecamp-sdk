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

public struct TodoRepetitionScheduleAttributes: Codable, Sendable {
    public let schedule: TodoRepetitionPattern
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
