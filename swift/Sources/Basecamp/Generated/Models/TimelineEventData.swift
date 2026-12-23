// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// Schedule-entry timing carried on schedule_entry_* timeline events. starts_at
/// and ends_at are date-or-timestamp: a full ISO 8601 timestamp for timed
/// entries, or a bare date (YYYY-MM-DD) when all_day is true. Modeled as
/// ISO8601DateOrTimestamp (mirroring ScheduleEntry): no date format, so both
/// forms decode, and Go and Rust read them as FlexibleTime, the other SDKs as
/// strings (SPEC.md §10, Date/Time Fields).
public struct TimelineEventData: Codable, Sendable {
    /// Whether the entry is all-day. BC3 emits all three members unconditionally
    /// whenever the data object is present (schedule_entry_* events), so they are
    /// required within this struct.
    public let allDay: Bool
    /// A schedule entry bound: a bare date (`2026-06-01`) for an all-day entry and a
    /// full timestamp otherwise, because BC3 renders `starts_at_date_or_time`. Kept
    /// verbatim on both sides (SPEC.md §5, Write Surface (Schedule
    /// Entries); §10, Date/Time Fields).
    public let endsAt: FlexibleTime?
    /// A schedule entry bound: a bare date (`2026-06-01`) for an all-day entry and a
    /// full timestamp otherwise, because BC3 renders `starts_at_date_or_time`. Kept
    /// verbatim on both sides (SPEC.md §5, Write Surface (Schedule
    /// Entries); §10, Date/Time Fields).
    public let startsAt: FlexibleTime?

    public init(allDay: Bool, endsAt: FlexibleTime?, startsAt: FlexibleTime?) {
        self.allDay = allDay
        self.endsAt = endsAt
        self.startsAt = startsAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.allDay = try container.decode(Bool.self, forKey: "allDay")
        self.endsAt = try container.decode(FlexibleTime?.self, forKey: "endsAt")
        self.startsAt = try container.decode(FlexibleTime?.self, forKey: "startsAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.allDay, forKey: "allDay")
        try container.encode(self.endsAt, forKey: "endsAt")
        try container.encode(self.startsAt, forKey: "startsAt")
    }
}
