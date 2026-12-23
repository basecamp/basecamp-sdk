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

/// Identical to GetUpcomingScheduleOutput, member for member.
public struct GetMyUpcomingScheduleResponseContent: Codable, Sendable {
    /// To-dos, cards and steps assigned to the current user whose span, from
    /// their start date when they have one to their due date, overlaps the
    /// window. Always present.
    public let assignables: [UpcomingAssignable]
    /// Occurrences of recurring entries that overlap the window. Always present.
    public let recurringScheduleEntryOccurrences: [UpcomingScheduleEntry]
    /// One-time entries the current user takes part in that overlap the window,
    /// chronological: one that started before the window and is still running is
    /// included. Always present.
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
