// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct Recording: Codable, Sendable {
    /// The record's web address, to open in Basecamp or a browser.
    public let appUrl: String
    public let bucket: RecordingBucket
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let status: RecordingStatus
    public let title: String
    public let type: RecordingType
    public let updatedAt: Date
    /// The record's address in the API: JSON, for the SDK. To open the record in
    /// Basecamp or a browser, use `app_url`. Exception: in the `type=Door` (external-link)
    /// projection, `url` is the door's **external destination address** (e.g. the
    /// Figma/Dropbox URL) and `app_url` is the Basecamp redirector — see the
    /// door-specific `service`/`description` fields below.
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    /// Boost count/URL. Carried on boostable recordings — notably the account-wide
    /// aggregate feeds (`/messages.json`, `/comments.json`), whose type-specific
    /// partials render with `boostable: true`. Optional (absent on non-boostable
    /// recordings and on the base/webhook partial).
    public var boostsCount: Int32?
    public var boostsUrl: String?
    /// URL of the Bubble Up record for this recording (BC5 addition). Optional
    /// here because this is a polymorphic projection:
    /// `recordings/_recording.json.jbuilder` emits the key only when the caller
    /// passes `local_assigns[:bubbleupable]`, and `todolists/_todolist` is the
    /// only partial that does. So a Todolist-shaped instance carries it and the
    /// other recording types do not.
    public var bubbleUpUrl: String?
    public var category: RecordingCategory?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var content: String?
    /// Rich-text companion arrays carried through the generic recording
    /// projection (`to_recordable_partial_path` renders the full type-specific
    /// partial). A given recording is one type, so it carries only the array
    /// matching its rich-text attribute (`content_attachments` for a
    /// Comment/Message, `description_attachments` for a Todo/Card); a
    /// webhook-sourced recording (base partial) carries neither. Optional (no
    /// `@required`), non-nullable.
    public var contentAttachments: [RichTextAttachment]?
    /// Present on a message, document or comment (BC3 #15108, #15264): see
    /// `Message.content_version`, `Document.content_version` and
    /// `Comment.content_version`.
    public var contentVersion: String?
    /// Rich-text (HTML) description shown beneath an external link. Present only
    /// on `Door` recordings returned by the `type=Door` recordings query (the only
    /// endpoint that returns the full door shape). The external destination
    /// address is `url` (not this field); `app_url` is the Basecamp redirector.
    /// See `spec/api-gaps/external-links-doors.md`.
    public var description: String?
    /// See `content_attachments` — the description-attribute companion array.
    public var descriptionAttachments: [RichTextAttachment]?
    /// Backlinks only: plain text around the link, up to ten words on each side,
    /// with `…` where it was cut. Null when the link's text isn't in the
    /// recording's text.
    public var excerpt: String?
    /// Backlinks only: the link's text, to highlight in `excerpt`. Match it
    /// without regard to case. Null when `excerpt` is.
    public var excerptHighlight: String?
    /// Sender of an inbox forward. Present on `Inbox::Forward` recordings — notably
    /// the `/forwards.json` aggregate feed, whose forward partial renders `from`.
    public var from: String?
    /// Check-in grouping date (YYYY-MM-DD). Present on automatic check-in answer
    /// (`Question::Answer`) recordings — notably the `/checkins.json` aggregate
    /// feed, whose answer partial renders `group_on`.
    public var groupOn: CalendarDate?
    public var parent: RecordingParent?
    /// Backlinks only: the Ping's name, when this recording is in a Ping. An
    /// unnamed Ping is named for the other people in it.
    public var pingTitle: String?
    /// Ordinal position within the project's External links section. Present on
    /// `Door` (external-link) recordings.
    public var position: Int32?
    /// Backlinks only: when this recording was last saved with the link in it.
    public var referencedAt: Date?
    /// Reply count/URL for an inbox forward. Present on `Inbox::Forward`
    /// recordings — notably the `/forwards.json` aggregate feed.
    public var repliesCount: Int32?
    public var repliesUrl: String?
    public var service: DoorService?
    /// Message subject. Present on `Message` recordings — notably the account-wide
    /// `/messages.json` aggregate feed, whose message partial renders `subject`.
    public var subject: String?
    public var subscriptionUrl: String?
    public var subtasksCompletedCount: Int32?
    /// Subtask count/URL. Carried on subtaskable recordings — to-dos and cards,
    /// whose type-specific partials render with `subtaskable: true` (BC3
    /// #12659). Optional (absent on every other recording type and on the
    /// base/webhook partial).
    public var subtasksCount: Int32?
    public var subtasksUrl: String?

    public init(
        appUrl: String,
        bucket: RecordingBucket,
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        status: RecordingStatus,
        title: String,
        type: RecordingType,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        bubbleUpUrl: String? = nil,
        category: RecordingCategory? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        content: String? = nil,
        contentAttachments: [RichTextAttachment]? = nil,
        contentVersion: String? = nil,
        description: String? = nil,
        descriptionAttachments: [RichTextAttachment]? = nil,
        excerpt: String? = nil,
        excerptHighlight: String? = nil,
        from: String? = nil,
        groupOn: CalendarDate? = nil,
        parent: RecordingParent? = nil,
        pingTitle: String? = nil,
        position: Int32? = nil,
        referencedAt: Date? = nil,
        repliesCount: Int32? = nil,
        repliesUrl: String? = nil,
        service: DoorService? = nil,
        subject: String? = nil,
        subscriptionUrl: String? = nil,
        subtasksCompletedCount: Int32? = nil,
        subtasksCount: Int32? = nil,
        subtasksUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.bubbleUpUrl = bubbleUpUrl
        self.category = category
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.content = content
        self.contentAttachments = contentAttachments
        self.contentVersion = contentVersion
        self.description = description
        self.descriptionAttachments = descriptionAttachments
        self.excerpt = excerpt
        self.excerptHighlight = excerptHighlight
        self.from = from
        self.groupOn = groupOn
        self.parent = parent
        self.pingTitle = pingTitle
        self.position = position
        self.referencedAt = referencedAt
        self.repliesCount = repliesCount
        self.repliesUrl = repliesUrl
        self.service = service
        self.subject = subject
        self.subscriptionUrl = subscriptionUrl
        self.subtasksCompletedCount = subtasksCompletedCount
        self.subtasksCount = subtasksCount
        self.subtasksUrl = subtasksUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(RecordingBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(RecordingType.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.bubbleUpUrl = try container.decodeIfPresent(String.self, forKey: "bubbleUpUrl")
        self.category = try container.decodeIfPresent(RecordingCategory.self, forKey: "category")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.contentAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "contentAttachments")
        self.contentVersion = try container.decodeIfPresent(String.self, forKey: "contentVersion")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.descriptionAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.excerpt = try container.decodeIfPresent(String.self, forKey: "excerpt")
        self.excerptHighlight = try container.decodeIfPresent(String.self, forKey: "excerptHighlight")
        self.from = try container.decodeIfPresent(String.self, forKey: "from")
        self.groupOn = try container.decodeIfPresent(CalendarDate.self, forKey: "groupOn")
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: "parent")
        self.pingTitle = try container.decodeIfPresent(String.self, forKey: "pingTitle")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.referencedAt = try container.decodeWireInstantIfPresent(forKey: "referencedAt")
        self.repliesCount = try container.decodeIfPresent(Int32.self, forKey: "repliesCount")
        self.repliesUrl = try container.decodeIfPresent(String.self, forKey: "repliesUrl")
        self.service = try container.decodeIfPresent(DoorService.self, forKey: "service")
        self.subject = try container.decodeIfPresent(String.self, forKey: "subject")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.subtasksCompletedCount = try container.decodeIfPresent(Int32.self, forKey: "subtasksCompletedCount")
        self.subtasksCount = try container.decodeIfPresent(Int32.self, forKey: "subtasksCount")
        self.subtasksUrl = try container.decodeIfPresent(String.self, forKey: "subtasksUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.bubbleUpUrl, forKey: "bubbleUpUrl")
        try container.encodeIfPresent(self.category, forKey: "category")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.contentAttachments, forKey: "contentAttachments")
        try container.encodeIfPresent(self.contentVersion, forKey: "contentVersion")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encodeIfPresent(self.excerpt, forKey: "excerpt")
        try container.encodeIfPresent(self.excerptHighlight, forKey: "excerptHighlight")
        try container.encodeIfPresent(self.from, forKey: "from")
        try container.encodeIfPresent(self.groupOn, forKey: "groupOn")
        try container.encodeIfPresent(self.parent, forKey: "parent")
        try container.encodeIfPresent(self.pingTitle, forKey: "pingTitle")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeWireInstantIfPresent(self.referencedAt, forKey: "referencedAt")
        try container.encodeIfPresent(self.repliesCount, forKey: "repliesCount")
        try container.encodeIfPresent(self.repliesUrl, forKey: "repliesUrl")
        try container.encodeIfPresent(self.service, forKey: "service")
        try container.encodeIfPresent(self.subject, forKey: "subject")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeIfPresent(self.subtasksCompletedCount, forKey: "subtasksCompletedCount")
        try container.encodeIfPresent(self.subtasksCount, forKey: "subtasksCount")
        try container.encodeIfPresent(self.subtasksUrl, forKey: "subtasksUrl")
    }
}

extension Recording {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `bubble_up_url` as a typed `BubbleUpLink` (SPEC §24).
    public var bubbleUpLink: BubbleUpLink? { bubbleUpUrl.map(BubbleUpLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
