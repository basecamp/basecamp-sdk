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

public struct ScheduleEntry: Codable, Sendable {
    /// Always sent. schedule_entries.all_day is NOT NULL with a false default,
    /// and every partial that renders an entry emits it.
    public let allDay: Bool
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let descriptionAttachments: [RichTextAttachment]
    /// Always sent. See starts_at for the date-vs-timestamp rendering.
    public let endsAt: FlexibleTime
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    /// Always sent, and a date rather than a timestamp for an all-day entry:
    /// BC3 renders starts_at_date_or_time, which is `starts_at.to_date` unless
    /// the entry is timed, so an all-day entry reads back as `2016-06-01` and a
    /// timed one as a full timestamp. The sibling all_day field discriminates.
    ///
    /// ISO8601DateOrTimestamp carries no date format, so both shapes decode;
    /// treat the value as opaque and round-trip it verbatim rather than parsing
    /// it into a date type and re-rendering, which would rewrite an all-day
    /// entry's bounds.
    public let startsAt: FlexibleTime
    public let status: RecordingStatus
    public let summary: String
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var description: String?
    /// Whether the entry is highlighted on the schedule.
    ///
    /// Under-modelled for the same reason as join_url, and more plainly so: this
    /// one is not even nullable (`schedule_entries.highlighted` is NOT NULL with
    /// a false default), so the entry partial's unconditional emission makes it
    /// straightforwardly @required. Tracked with join_url.
    public var highlighted: Bool?
    /// The entry's join link, or null when it has none.
    ///
    /// Sent under this key rather than `url`, which is the entry's own Basecamp
    /// API URL: recordings/_recording writes that key first and the entry partial
    /// renders after it. Write it back through the `url` member of
    /// ReplaceScheduleEntry — the two spellings are deliberate, not a typo.
    ///
    /// Optional is now UNDER-modelled, and deliberately left that way for one
    /// release. Every operation that still returns this structure —
    /// GetScheduleEntry, GetScheduleEntryOccurrence, ListScheduleEntries,
    /// CreateScheduleEntry, ReplaceScheduleEntry — renders
    /// schedules/entries/_entry, which emits this key unconditionally, so it is
    /// really required-and-nullable.
    ///
    /// It was optional because this structure used to cover two wire shapes: the
    /// reduced schedules/calendar/_entry, which omits it, reached here through
    /// GetUpcomingSchedule. That is no longer true — the report has its own
    /// UpcomingScheduleEntry projection (#635) — so the reason is retired and
    /// only the cost of tightening remains. Promoting it is a separate contract
    /// change: it forces every inline schedule-entry stub across six SDKs to
    /// carry the key, and pairs with a required-and-nullable jsonAdd, so it
    /// belongs in its own reviewable diff rather than riding this one.
    public var joinUrl: String?
    public var participants: [Person]?
    public var recurrenceSchedule: RecurrenceSchedule?
    public var subscriptionUrl: String?

    public init(
        allDay: Bool,
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        descriptionAttachments: [RichTextAttachment],
        endsAt: FlexibleTime,
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        startsAt: FlexibleTime,
        status: RecordingStatus,
        summary: String,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        description: String? = nil,
        highlighted: Bool? = nil,
        joinUrl: String? = nil,
        participants: [Person]? = nil,
        recurrenceSchedule: RecurrenceSchedule? = nil,
        subscriptionUrl: String? = nil
    ) {
        self.allDay = allDay
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.descriptionAttachments = descriptionAttachments
        self.endsAt = endsAt
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.startsAt = startsAt
        self.status = status
        self.summary = summary
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.description = description
        self.highlighted = highlighted
        self.joinUrl = joinUrl
        self.participants = participants
        self.recurrenceSchedule = recurrenceSchedule
        self.subscriptionUrl = subscriptionUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.allDay = try container.decode(Bool.self, forKey: "allDay")
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.descriptionAttachments = try container.decode([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.endsAt = try container.decode(FlexibleTime.self, forKey: "endsAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.parent = try container.decode(RecordingParent.self, forKey: "parent")
        self.startsAt = try container.decode(FlexibleTime.self, forKey: "startsAt")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.summary = try container.decode(String.self, forKey: "summary")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.highlighted = try container.decodeIfPresent(Bool.self, forKey: "highlighted")
        self.joinUrl = try container.decodeIfPresent(String.self, forKey: "joinUrl")
        self.participants = try container.decodePeopleIfPresent([Person].self, forKey: "participants")
        self.recurrenceSchedule = try container.decodeIfPresent(RecurrenceSchedule.self, forKey: "recurrenceSchedule")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.allDay, forKey: "allDay")
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encode(self.endsAt, forKey: "endsAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.startsAt, forKey: "startsAt")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.summary, forKey: "summary")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.highlighted, forKey: "highlighted")
        try container.encodeIfPresent(self.joinUrl, forKey: "joinUrl")
        try container.encodeIfPresent(self.participants, forKey: "participants")
        try container.encodeIfPresent(self.recurrenceSchedule, forKey: "recurrenceSchedule")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
    }
}

extension ScheduleEntry {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
