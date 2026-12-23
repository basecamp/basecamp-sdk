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

public struct CreateScheduleEntryRequest: Codable, Sendable {
    public var allDay: Bool?
    public var description: String?
    /// The entry's end. See starts_at for the date-vs-timestamp rule.
    public let endsAt: String
    /// Whether the entry is highlighted on the schedule. Defaults to false.
    ///
    /// Do not send an explicit null: `schedule_entries.highlighted` is NOT NULL,
    /// so BC3 raises rather than falling back to the default. Omit it instead —
    /// every SDK's request compactor already drops unset members.
    public var highlighted: Bool?
    public var notify: Bool?
    public var participantIds: [Int]?
    public var recurrenceSchedule: ScheduleEntryRecurrence?
    /// The date the recurrence ends, as `YYYY-MM-DD`. Omit it to
    /// recur indefinitely. A top-level parameter beside recurrence_schedule, not
    /// a member of it; it reads back as `recurrence_schedule.end_date`.
    public var recursUntil: String?
    /// The entry's start, as a bare date ("2026-06-01") for an all-day entry or a
    /// full timestamp ("2026-06-01T09:00:00Z") otherwise — the same two forms the
    /// response renders, and the same two ReplaceScheduleEntry accepts.
    ///
    /// Create and replace share one permit list:
    /// `Schedules::Entries::BaseController#base_schedule_entry_params` is what
    /// both `new_schedule_entry_params` and `update_schedule_entry_params` call,
    /// and Schedule::Entry does no format-specific parsing of either bound, so
    /// whatever one operation takes the other takes too.
    ///
    /// Treat the value as opaque and send it verbatim. Parsing it into a
    /// date-time type and re-rendering rewrites an all-day entry's bounds into
    /// midnight timestamps, which is why every SDK models it as a string.
    public let startsAt: String
    /// Publication state at creation — `active|drafted`, defaulting to `active`
    /// for an API create.
    ///
    /// A top-level parameter, not part of the entry's attributes: `status` is a
    /// Recording column, so `wrap_parameters` leaves it outside the
    /// `schedule_entry` envelope and `Recording::StatusParam#status_param` reads
    /// it directly. On create it accepts `drafted`, `active`, `archived` or
    /// `trashed` and raises `ActionController::BadRequest` — a 400, not a 422 —
    /// for anything else; the two documented values are the two worth sending.
    ///
    /// Unlike messages and documents, schedule-entry drafts are not listed by
    /// GetMyDrafts.
    public var status: String?
    public var subscriptions: [Int]?
    public let summary: String
    /// The time zone a recurring timed entry recurs in, so its occurrences keep
    /// their wall-clock time across daylight-saving changes. A Rails name
    /// ("Central Time (US & Canada)") or an IANA identifier ("America/Chicago"),
    /// which BC3 maps to the matching Rails zone. Defaults to the creator's
    /// time zone.
    ///
    /// It anchors the recurrence, not the bounds: starts_at and ends_at are
    /// instants on an API request whatever this says, and the zone decides
    /// which local hour and minute recurrence_schedule repeats. BC3 clears it
    /// on an all-day entry, stores it with no effect the API shows on a timed
    /// one-off, and a name it doesn't recognize is dropped without
    /// an error, falling back to the default
    /// (`Schedule::Entry::Recurrable#time_zone_name=` through
    /// `TimeZoneIdentifier.normalize`, then
    /// `Schedules::EntriesController#new_schedule_entry`).
    ///
    /// Permitted by `Schedules::Entries::BaseController#base_schedule_entry_params`
    /// but not yet in BC3's API docs, and not in the response: read the zone's
    /// effect back from recurrence_schedule.hour and minute.
    public var timeZoneName: String?
    /// The entry's join link — a video-call URL or similar, up to 2500
    /// characters, validated as a URL when present. A scheme-less value is
    /// normalized to `https://`.
    ///
    /// Spell it `url` on the way in and read it back as `join_url`: the response
    /// key `url` is the entry's own Basecamp API URL, written by a partial that
    /// renders before this field, so BC3 emits the join link under a
    /// non-colliding name. Sending `join_url` instead is silently dropped by
    /// strong parameters — the create succeeds with no join link.
    ///
    /// Accepted on create since long before it was documented:
    /// `Schedules::Entries::BaseController#base_schedule_entry_params` permits it
    /// and `new_schedule_entry_params` passes it through unchanged for API
    /// requests. Modeling it only on ReplaceScheduleEntry forced callers into a
    /// three-request read-modify-write for a field the create already took — and
    /// create is the notifying write, so participants learned about a video call
    /// before its link existed.
    public var url: String?
    public var visibleToClients: Bool?

    public init(
        allDay: Bool? = nil,
        description: String? = nil,
        endsAt: String,
        highlighted: Bool? = nil,
        notify: Bool? = nil,
        participantIds: [Int]? = nil,
        recurrenceSchedule: ScheduleEntryRecurrence? = nil,
        recursUntil: String? = nil,
        startsAt: String,
        status: String? = nil,
        subscriptions: [Int]? = nil,
        summary: String,
        timeZoneName: String? = nil,
        url: String? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.allDay = allDay
        self.description = description
        self.endsAt = endsAt
        self.highlighted = highlighted
        self.notify = notify
        self.participantIds = participantIds
        self.recurrenceSchedule = recurrenceSchedule
        self.recursUntil = recursUntil
        self.startsAt = startsAt
        self.status = status
        self.subscriptions = subscriptions
        self.summary = summary
        self.timeZoneName = timeZoneName
        self.url = url
        self.visibleToClients = visibleToClients
    }
}
