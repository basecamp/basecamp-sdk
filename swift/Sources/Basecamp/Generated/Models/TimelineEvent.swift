// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct TimelineEvent: Codable, Sendable {
    public var action: String?
    public var appUrl: String?
    /// Files attached to the event's recording, when it has any. Heterogeneous:
    /// an upload-kind recording contributes its full Upload shape, while other
    /// recordings contribute rich-text attachment/blob partials. Modeled as an
    /// optional-field superset so a single element type decodes either variant;
    /// consumers should treat the per-variant fields as present-or-absent.
    public var attachments: [TimelineAttachment]?
    /// Avatar URLs of participants — populated for chat_transcript_rollup events
    /// (the people summarized in the rollup); an empty array otherwise.
    public var avatarsSample: [String]?
    public var bucket: TimelineBucket?
    public var createdAt: Date?
    public var creator: Person?
    public var data: TimelineEventData?
    public var id: Int?
    /// What kind of activity the event records. Open, non-exhaustive vocabulary —
    /// BC3 documents "common values include" and adds new kinds over time, so
    /// treat unrecognized values as valid. Common values include message_created,
    /// comment_created, todo_created, todo_completed, upload_created,
    /// document_created, google_document_created, schedule_entry_created,
    /// schedule_entry_rescheduled, question_created, question_answer_created,
    /// chat_transcript_rollup, kanban_card_created, kanban_card_completed,
    /// inbox_forward_created, client_correspondence_created, dock_created, and
    /// project_access_changed.
    public var kind: String?
    public var parentRecordingId: Int?
    public var summaryExcerpt: String?
    public var target: String?
    public var title: String?
    public var url: String?

    public init(
        action: String? = nil,
        appUrl: String? = nil,
        attachments: [TimelineAttachment]? = nil,
        avatarsSample: [String]? = nil,
        bucket: TimelineBucket? = nil,
        createdAt: Date? = nil,
        creator: Person? = nil,
        data: TimelineEventData? = nil,
        id: Int? = nil,
        kind: String? = nil,
        parentRecordingId: Int? = nil,
        summaryExcerpt: String? = nil,
        target: String? = nil,
        title: String? = nil,
        url: String? = nil
    ) {
        self.action = action
        self.appUrl = appUrl
        self.attachments = attachments
        self.avatarsSample = avatarsSample
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.data = data
        self.id = id
        self.kind = kind
        self.parentRecordingId = parentRecordingId
        self.summaryExcerpt = summaryExcerpt
        self.target = target
        self.title = title
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.action = try container.decodeIfPresent(String.self, forKey: "action")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.attachments = try container.decodeIfPresent([TimelineAttachment].self, forKey: "attachments")
        self.avatarsSample = try container.decodeIfPresent([String].self, forKey: "avatarsSample")
        self.bucket = try container.decodeIfPresent(TimelineBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: "createdAt")
        self.creator = try container.decodeIfPresent(Person.self, forKey: "creator")
        self.data = try container.decodeIfPresent(TimelineEventData.self, forKey: "data")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.kind = try container.decodeIfPresent(String.self, forKey: "kind")
        self.parentRecordingId = try container.decodeIfPresent(Int.self, forKey: "parentRecordingId")
        self.summaryExcerpt = try container.decodeIfPresent(String.self, forKey: "summaryExcerpt")
        self.target = try container.decodeIfPresent(String.self, forKey: "target")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.action, forKey: "action")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.attachments, forKey: "attachments")
        try container.encodeIfPresent(self.avatarsSample, forKey: "avatarsSample")
        try container.encodeIfPresent(self.bucket, forKey: "bucket")
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: "createdAt")
        try container.encodeIfPresent(self.creator, forKey: "creator")
        try container.encodeIfPresent(self.data, forKey: "data")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.kind, forKey: "kind")
        try container.encodeIfPresent(self.parentRecordingId, forKey: "parentRecordingId")
        try container.encodeIfPresent(self.summaryExcerpt, forKey: "summaryExcerpt")
        try container.encodeIfPresent(self.target, forKey: "target")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
