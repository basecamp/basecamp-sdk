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

public struct ReplaceScheduleEntryRequest: Codable, Sendable {
    /// Whether the entry occupies whole days rather than a time range.
    ///
    /// Omitting it keeps it. `schedule_entries.all_day` is NOT NULL with a
    /// `false` default, and the SDK's replace sends an unset one as false, which
    /// turns an all-day entry into a midnight-to-midnight timed one.
    ///
    /// Sending an explicit null is worse than omitting it: the column rejects
    /// NULL, so BC3 raises rather than falling back to the default. The same is
    /// true of highlighted.
    public var allDay: Bool?
    public var description: String?
    /// The entry's end. See starts_at for the date-vs-timestamp rule.
    public let endsAt: String
    /// Whether the entry is highlighted on the schedule.
    ///
    /// Omitting this member preserves the current highlight; sending false
    /// removes it. Preserved on omission because until basecamp/bc3#12502 the
    /// field was writable but never returned, so no caller could resend it.
    public var highlighted: Bool?
    public var notify: Bool?
    /// Replaces the entry's participants.
    ///
    /// Omitting this member preserves the current participants; sending an empty
    /// array clears them. That guarantee is BC3-side and recent: until
    /// basecamp/bc3#12425, `Schedules::EntriesController#update` called
    /// `replace_participants` unconditionally, so any update omitting the key —
    /// including the shape in BC3's own "Update a schedule entry" doc example —
    /// silently removed every participant and notified each one. The controller
    /// now guards on the request actually addressing participants.
    public var participantIds: [Int]?
    /// The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
    /// full timestamp otherwise. Same rule as CreateScheduleEntry: send it
    /// verbatim, never parsed and re-rendered.
    public let startsAt: String
    public var summary: String?
    /// The entry's join link — a video-call URL or similar, up to 2500
    /// characters, validated as a URL when present.
    ///
    /// Omitting this member preserves the current join link; sending an empty
    /// string clears it. Read it back as `join_url`, never as `url`: the entry's
    /// `url` is its own Basecamp API URL, written by a partial that renders
    /// before this one, so BC3 emits the join link under a non-colliding key.
    /// Echoing the response's `url` into this member would write the API URL into
    /// the join link.
    public var url: String?

    public init(
        allDay: Bool? = nil,
        description: String? = nil,
        endsAt: String,
        highlighted: Bool? = nil,
        notify: Bool? = nil,
        participantIds: [Int]? = nil,
        startsAt: String,
        summary: String? = nil,
        url: String? = nil
    ) {
        self.allDay = allDay
        self.description = description
        self.endsAt = endsAt
        self.highlighted = highlighted
        self.notify = notify
        self.participantIds = participantIds
        self.startsAt = startsAt
        self.summary = summary
        self.url = url
    }
}
