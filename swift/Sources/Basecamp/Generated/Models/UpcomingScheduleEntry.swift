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

/// One schedule entry as the upcoming-schedule report renders it.
///
/// This is NOT the ScheduleEntry projection. BC3 renders this report through
/// `app/views/api/schedules/calendar/_entry.json.jbuilder`, a purpose-built
/// calendar partial, while GetScheduleEntry, GetScheduleEntryOccurrence,
/// ListScheduleEntries, CreateScheduleEntry and ReplaceScheduleEntry all render
/// `schedules/entries/_entry.json.jbuilder` on top of the shared recording
/// partial. The calendar partial does not render `recordings/_recording` at
/// all — it writes its own keys — so relative to ScheduleEntry it drops
/// `created_at`, `updated_at`, `title`, `inherits_status`,
/// `description_attachments`, `description`, `bookmark_url`,
/// `subscription_url`, `comments_url`, `join_url`, `boosts_count` and
/// `boosts_url`, narrows `bucket` to id + name and `parent` to id + title, and
/// adds `recurring`, which no other schedule-entry projection emits.
///
/// Every member here but `highlighted` is @required because the partial emits
/// every key unconditionally: there is no `if` in it. `highlighted` is the one
/// a server can lack (see it below).
public struct UpcomingScheduleEntry: Codable, Sendable {
    /// Whether the entry occupies whole days rather than a time range.
    /// Discriminates the two renderings of starts_at/ends_at below.
    public let allDay: Bool
    public let appUrl: String
    public let bucket: UpcomingScheduleBucket
    /// Comments on the entry — or, for an occurrence, on that occurrence.
    public let commentsCount: Int32
    public let creator: UpcomingSchedulePerson
    /// See starts_at for the date-vs-timestamp rendering.
    public let endsAt: FlexibleTime
    public let id: Int
    public let parent: UpcomingAssignableParent
    /// Everyone attending. Present and possibly empty, never absent.
    public let participants: [UpcomingSchedulePerson]
    /// Whether the entry repeats. Emitted only by this partial —
    /// `recording.schedule_entry.recurring?`, i.e. whether the entry carries a
    /// recurrence schedule.
    ///
    /// It also discriminates the two envelope arrays: BC3 selects
    /// `schedule_entries` with `recurrence_schedule: nil` and
    /// `recurring_schedule_entry_occurrences` with `recurrence_schedule` NOT
    /// NULL, so this reads false throughout the first array and true throughout
    /// the second.
    public let recurring: Bool
    /// A date for an all-day entry and a full timestamp for a timed one —
    /// `starts_at_date_or_time`, the same rendering ScheduleEntry documents.
    /// Treat it as opaque and round-trip it verbatim; the all_day sibling
    /// discriminates.
    public let startsAt: FlexibleTime
    public let status: RecordingStatus
    public let summary: String
    /// Always the literal string "ScheduleEntry" — the calendar partial hardcodes
    /// it rather than deriving it from the recordable, so an occurrence reads
    /// back as "ScheduleEntry" too, not "Schedule::Entry::Occurrence".
    public let type: String
    /// The entry's own Basecamp API URL. Unlike the ScheduleEntry projection,
    /// this report never carries the entry's join link, so `url` here has no
    /// `join_url` sibling to be confused with.
    public let url: String
    public let visibleToClients: Bool
    /// Whether the entry is highlighted on its schedule. An occurrence reports
    /// its recurring entry's highlight: the report renders a copy of the entry's
    /// recordable for each occurrence, as GetScheduleEntryOccurrence does.
    ///
    /// BC3 #14912 added it to the calendar partial. A server without that change
    /// omits the key, so it is optional rather than @required: a missing
    /// @required member fails a strict decoder on the whole response, which is
    /// how this report became undecodable in Swift before (#635). Read an absent
    /// value as unknown, not as false.
    public var highlighted: Bool?

    public init(
        allDay: Bool,
        appUrl: String,
        bucket: UpcomingScheduleBucket,
        commentsCount: Int32,
        creator: UpcomingSchedulePerson,
        endsAt: FlexibleTime,
        id: Int,
        parent: UpcomingAssignableParent,
        participants: [UpcomingSchedulePerson],
        recurring: Bool,
        startsAt: FlexibleTime,
        status: RecordingStatus,
        summary: String,
        type: String,
        url: String,
        visibleToClients: Bool,
        highlighted: Bool? = nil
    ) {
        self.allDay = allDay
        self.appUrl = appUrl
        self.bucket = bucket
        self.commentsCount = commentsCount
        self.creator = creator
        self.endsAt = endsAt
        self.id = id
        self.parent = parent
        self.participants = participants
        self.recurring = recurring
        self.startsAt = startsAt
        self.status = status
        self.summary = summary
        self.type = type
        self.url = url
        self.visibleToClients = visibleToClients
        self.highlighted = highlighted
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.allDay = try container.decode(Bool.self, forKey: "allDay")
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(UpcomingScheduleBucket.self, forKey: "bucket")
        self.commentsCount = try container.decode(Int32.self, forKey: "commentsCount")
        self.creator = try container.decode(UpcomingSchedulePerson.self, forKey: "creator")
        self.endsAt = try container.decode(FlexibleTime.self, forKey: "endsAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.parent = try container.decode(UpcomingAssignableParent.self, forKey: "parent")
        self.participants = try container.decode([UpcomingSchedulePerson].self, forKey: "participants")
        self.recurring = try container.decode(Bool.self, forKey: "recurring")
        self.startsAt = try container.decode(FlexibleTime.self, forKey: "startsAt")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.summary = try container.decode(String.self, forKey: "summary")
        self.type = try container.decode(String.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.highlighted = try container.decodeIfPresent(Bool.self, forKey: "highlighted")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.allDay, forKey: "allDay")
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.commentsCount, forKey: "commentsCount")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.endsAt, forKey: "endsAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.participants, forKey: "participants")
        try container.encode(self.recurring, forKey: "recurring")
        try container.encode(self.startsAt, forKey: "startsAt")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.summary, forKey: "summary")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.highlighted, forKey: "highlighted")
    }
}
