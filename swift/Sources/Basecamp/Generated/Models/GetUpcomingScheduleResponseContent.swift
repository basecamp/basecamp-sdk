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
import BasecampSharedTimelineEvent
import BasecampSharedTodo
import BasecampSharedTodoBucket

public struct GetUpcomingScheduleResponseContent: Codable, Sendable {
    /// Dated to-dos, cards and steps falling in the window. Always present.
    public let assignables: [UpcomingAssignable]
    /// Realized occurrences of recurring entries falling in the window. Rendered
    /// through the same calendar entry partial as schedule_entries, so the two
    /// arrays carry the same shape; an occurrence is distinguished only by its
    /// `recurring` flag being true. Always present.
    public let recurringScheduleEntryOccurrences: [UpcomingScheduleEntry]
    /// Non-recurring entries starting in the window, chronological. Always
    /// present — `reports/schedules/upcoming/index.json.jbuilder` writes all
    /// three keys unconditionally, so an empty window is three empty arrays
    /// rather than a missing key.
    public let scheduleEntries: [UpcomingScheduleEntry]

    public init(assignables: [UpcomingAssignable], recurringScheduleEntryOccurrences: [UpcomingScheduleEntry], scheduleEntries: [UpcomingScheduleEntry]) {
        self.assignables = assignables
        self.recurringScheduleEntryOccurrences = recurringScheduleEntryOccurrences
        self.scheduleEntries = scheduleEntries
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.assignables = try container.decode([UpcomingAssignable].self, forKey: "assignables")
        self.recurringScheduleEntryOccurrences = try container.decode([UpcomingScheduleEntry].self, forKey: "recurringScheduleEntryOccurrences")
        self.scheduleEntries = try container.decode([UpcomingScheduleEntry].self, forKey: "scheduleEntries")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.assignables, forKey: "assignables")
        try container.encode(self.recurringScheduleEntryOccurrences, forKey: "recurringScheduleEntryOccurrences")
        try container.encode(self.scheduleEntries, forKey: "scheduleEntries")
    }
}
