// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct BasecampNotification: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public let updatedAt: Date
    public var appUrl: String?
    /// The one image that stands for the ping (pings only): its custom image
    /// when one is set, the other person's avatar in a one-on-one, and
    /// otherwise the first four other people tiled into a circle, with a count
    /// of everyone when there are more. Absent on BC4.
    public var avatarUrl: String?
    public var bookmarkUrl: String?
    /// Scheduled resurfacing time when this item is queued as a scheduled
    /// Bubble Up (BC5 addition). Absent when there is no scheduled time.
    public var bubbleUpAt: Date?
    /// URL for the Bubble Up record covering this notification (BC5 addition).
    /// Eligibility-gated — only present on items the current user can bubble up.
    public var bubbleUpUrl: String?
    public var bucketName: String?
    public var contentExcerpt: String?
    public var creator: Person?
    /// The web address a link announcement points to, usually outside Basecamp;
    /// present only when the item is a link announcement.
    public var externalUrl: String?
    /// The icon a client shows for the item, finer-grained than `type`:
    /// `todo_added`, `todo_scheduled`, `kanban` or `subtask` for to-do,
    /// card and step events, and otherwise the readable's type in snake case
    /// (`recording`, `event`, …) (`My::ReadingsHelper#readable_icon_type`).
    /// Open-ended, so match the values you draw and fall back for the rest.
    /// Absent on BC4.
    public var iconType: String?
    /// Custom image URL (pings only)
    public var imageUrl: String?
    public var memoryUrl: String?
    /// Whether the ping has a custom name (pings only)
    public var named: Bool?
    /// Present on ping notifications
    public var participants: [Person]?
    public var previewableAttachments: [PreviewableAttachment]?
    public var readAt: Date?
    public var readableIdentifier: String?
    public var readableSgid: String?
    /// The notification category: `inbox`, `chats`, `pings`, `bubbles`,
    /// or `mentions`.
    public var section: String?
    public var subscribed: Bool?
    public var subscriptionUrl: String?
    public var title: String?
    public var type: String?
    public var unreadAt: Date?
    public var unreadCount: Int32?
    public var unreadUrl: String?

    public init(
        createdAt: Date,
        id: Int,
        updatedAt: Date,
        appUrl: String? = nil,
        avatarUrl: String? = nil,
        bookmarkUrl: String? = nil,
        bubbleUpAt: Date? = nil,
        bubbleUpUrl: String? = nil,
        bucketName: String? = nil,
        contentExcerpt: String? = nil,
        creator: Person? = nil,
        externalUrl: String? = nil,
        iconType: String? = nil,
        imageUrl: String? = nil,
        memoryUrl: String? = nil,
        named: Bool? = nil,
        participants: [Person]? = nil,
        previewableAttachments: [PreviewableAttachment]? = nil,
        readAt: Date? = nil,
        readableIdentifier: String? = nil,
        readableSgid: String? = nil,
        section: String? = nil,
        subscribed: Bool? = nil,
        subscriptionUrl: String? = nil,
        title: String? = nil,
        type: String? = nil,
        unreadAt: Date? = nil,
        unreadCount: Int32? = nil,
        unreadUrl: String? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.updatedAt = updatedAt
        self.appUrl = appUrl
        self.avatarUrl = avatarUrl
        self.bookmarkUrl = bookmarkUrl
        self.bubbleUpAt = bubbleUpAt
        self.bubbleUpUrl = bubbleUpUrl
        self.bucketName = bucketName
        self.contentExcerpt = contentExcerpt
        self.creator = creator
        self.externalUrl = externalUrl
        self.iconType = iconType
        self.imageUrl = imageUrl
        self.memoryUrl = memoryUrl
        self.named = named
        self.participants = participants
        self.previewableAttachments = previewableAttachments
        self.readAt = readAt
        self.readableIdentifier = readableIdentifier
        self.readableSgid = readableSgid
        self.section = section
        self.subscribed = subscribed
        self.subscriptionUrl = subscriptionUrl
        self.title = title
        self.type = type
        self.unreadAt = unreadAt
        self.unreadCount = unreadCount
        self.unreadUrl = unreadUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.avatarUrl = try container.decodeIfPresent(String.self, forKey: "avatarUrl")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.bubbleUpAt = try container.decodeWireInstantIfPresent(forKey: "bubbleUpAt")
        self.bubbleUpUrl = try container.decodeIfPresent(String.self, forKey: "bubbleUpUrl")
        self.bucketName = try container.decodeIfPresent(String.self, forKey: "bucketName")
        self.contentExcerpt = try container.decodeIfPresent(String.self, forKey: "contentExcerpt")
        self.creator = try container.decodeIfPresent(Person.self, forKey: "creator")
        self.externalUrl = try container.decodeIfPresent(String.self, forKey: "externalUrl")
        self.iconType = try container.decodeIfPresent(String.self, forKey: "iconType")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
        self.memoryUrl = try container.decodeIfPresent(String.self, forKey: "memoryUrl")
        self.named = try container.decodeIfPresent(Bool.self, forKey: "named")
        self.participants = try container.decodePeopleIfPresent([Person].self, forKey: "participants")
        self.previewableAttachments = try container.decodeIfPresent([PreviewableAttachment].self, forKey: "previewableAttachments")
        self.readAt = try container.decodeWireInstantIfPresent(forKey: "readAt")
        self.readableIdentifier = try container.decodeIfPresent(String.self, forKey: "readableIdentifier")
        self.readableSgid = try container.decodeIfPresent(String.self, forKey: "readableSgid")
        self.section = try container.decodeIfPresent(String.self, forKey: "section")
        self.subscribed = try container.decodeIfPresent(Bool.self, forKey: "subscribed")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.type = try container.decodeIfPresent(String.self, forKey: "type")
        self.unreadAt = try container.decodeWireInstantIfPresent(forKey: "unreadAt")
        self.unreadCount = try container.decodeIfPresent(Int32.self, forKey: "unreadCount")
        self.unreadUrl = try container.decodeIfPresent(String.self, forKey: "unreadUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.avatarUrl, forKey: "avatarUrl")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeWireInstantIfPresent(self.bubbleUpAt, forKey: "bubbleUpAt")
        try container.encodeIfPresent(self.bubbleUpUrl, forKey: "bubbleUpUrl")
        try container.encodeIfPresent(self.bucketName, forKey: "bucketName")
        try container.encodeIfPresent(self.contentExcerpt, forKey: "contentExcerpt")
        try container.encodeIfPresent(self.creator, forKey: "creator")
        try container.encodeIfPresent(self.externalUrl, forKey: "externalUrl")
        try container.encodeIfPresent(self.iconType, forKey: "iconType")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
        try container.encodeIfPresent(self.memoryUrl, forKey: "memoryUrl")
        try container.encodeIfPresent(self.named, forKey: "named")
        try container.encodeIfPresent(self.participants, forKey: "participants")
        try container.encodeIfPresent(self.previewableAttachments, forKey: "previewableAttachments")
        try container.encodeWireInstantIfPresent(self.readAt, forKey: "readAt")
        try container.encodeIfPresent(self.readableIdentifier, forKey: "readableIdentifier")
        try container.encodeIfPresent(self.readableSgid, forKey: "readableSgid")
        try container.encodeIfPresent(self.section, forKey: "section")
        try container.encodeIfPresent(self.subscribed, forKey: "subscribed")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.type, forKey: "type")
        try container.encodeWireInstantIfPresent(self.unreadAt, forKey: "unreadAt")
        try container.encodeIfPresent(self.unreadCount, forKey: "unreadCount")
        try container.encodeIfPresent(self.unreadUrl, forKey: "unreadUrl")
    }
}

extension BasecampNotification {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `bubble_up_url` as a typed `BubbleUpLink` (SPEC §24).
    public var bubbleUpLink: BubbleUpLink? { bubbleUpUrl.map(BubbleUpLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }

    /// `unread_url` as a typed `UnreadLink` (SPEC §24).
    public var unreadLink: UnreadLink? { unreadUrl.map(UnreadLink.init) }
}
