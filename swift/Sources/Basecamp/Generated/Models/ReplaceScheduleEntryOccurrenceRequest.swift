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

public struct ReplaceScheduleEntryOccurrenceRequest: Codable, Sendable {
    /// Whether it occupies whole days rather than a time range. Left out, it is
    /// false.
    public var allDay: Bool?
    /// Apply the change to every later occurrence too. Defaults to this one alone.
    /// Send recurrence_schedule with it, or the series stops recurring here.
    public var applyEditsToFuture: Bool?
    /// Left out, it is cleared.
    public var description: String?
    /// The occurrence's new end. See starts_at for the date-vs-timestamp rule.
    public let endsAt: String
    /// Whether it is highlighted on the schedule. Left out, it is false.
    public var highlighted: Bool?
    /// The people taking part. Left out, everyone is removed. They are subscribed
    /// to what the change applies to; with apply_edits_to_future they become its
    /// only subscribers.
    public var participantIds: [Int]?
    public var recurrenceSchedule: ScheduleEntryRecurrence?
    /// The date the recurrence ends, as `YYYY-MM-DD`. Used only with
    /// recurrence_schedule. Left out, the series recurs indefinitely, also when
    /// it had an end date before.
    public var recursUntil: String?
    /// The occurrence's new start, as a bare date for an all-day entry or a full
    /// timestamp otherwise. Same rule as CreateScheduleEntry: send it verbatim.
    public let startsAt: String
    /// Left out, it is cleared, and the entry reads back as "Untitled".
    public var summary: String?
    /// The join link, read back as `join_url`, never as `url`. Left out, it is
    /// cleared.
    public var url: String?

    public init(
        allDay: Bool? = nil,
        applyEditsToFuture: Bool? = nil,
        description: String? = nil,
        endsAt: String,
        highlighted: Bool? = nil,
        participantIds: [Int]? = nil,
        recurrenceSchedule: ScheduleEntryRecurrence? = nil,
        recursUntil: String? = nil,
        startsAt: String,
        summary: String? = nil,
        url: String? = nil
    ) {
        self.allDay = allDay
        self.applyEditsToFuture = applyEditsToFuture
        self.description = description
        self.endsAt = endsAt
        self.highlighted = highlighted
        self.participantIds = participantIds
        self.recurrenceSchedule = recurrenceSchedule
        self.recursUntil = recursUntil
        self.startsAt = startsAt
        self.summary = summary
        self.url = url
    }
}
