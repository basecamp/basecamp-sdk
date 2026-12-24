// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct BasecampNotification: Codable, Sendable {
    public let appUrl: String
    public let bookmarkUrl: String
    public let bucketName: String
    public let createdAt: Date
    public let creator: Person
    /// The icon a client shows for the item, finer-grained than `type`:
    /// `todo_added`, `todo_scheduled`, `kanban` or `subtask` for to-do,
    /// card and step events, and otherwise the readable's type in snake case
    /// (`recording`, `event`, …) (`My::ReadingsHelper#readable_icon_type`).
    /// Open-ended, so match the values you draw and fall back for the rest.
    public let iconType: String
    public let id: Int
    public let readableIdentifier: String
    public let readableSgid: String
    /// The notification category: `inbox`, `chats`, `pings`, `bubbles`,
    /// or `mentions`.
    public let section: String
    public let subscribed: Bool
    public let title: String
    public let type: String
    public let unreadCount: Int32
    public let unreadUrl: String
    public let updatedAt: Date
    /// The one image that stands for the ping (pings only): its custom image
    /// when one is set, the other person's avatar in a one-on-one, and
    /// otherwise the first four other people tiled into a circle, with a count
    /// of everyone when there are more. Absent on BC4.
    public var avatarUrl: String?
    /// Scheduled resurfacing time when this item is queued as a scheduled
    /// Bubble Up (BC5 addition). Absent when there is no scheduled time.
    public var bubbleUpAt: Date?
    /// URL for the Bubble Up record covering this notification (BC5 addition).
    /// Eligibility-gated — only present on items the current user can bubble up.
    public var bubbleUpUrl: String?
    public var contentExcerpt: String?
    /// The web address a link announcement points to, usually outside Basecamp;
    /// present only when the item is a link announcement.
    public var externalUrl: String?
    /// Custom image URL (pings only)
    public var imageUrl: String?
    public var memoryUrl: String?
    /// Whether the ping has a custom name (pings only)
    public var named: Bool?
    /// Present on ping notifications
    public var participants: [Person]?
    public var previewableAttachments: [PreviewableAttachment]?
    public var readAt: Date?
    public var subscriptionUrl: String?
    public var unreadAt: Date?

    public init(
        appUrl: String,
        bookmarkUrl: String,
        bucketName: String,
        createdAt: Date,
        creator: Person,
        iconType: String,
        id: Int,
        readableIdentifier: String,
        readableSgid: String,
        section: String,
        subscribed: Bool,
        title: String,
        type: String,
        unreadCount: Int32,
        unreadUrl: String,
        updatedAt: Date,
        avatarUrl: String? = nil,
        bubbleUpAt: Date? = nil,
        bubbleUpUrl: String? = nil,
        contentExcerpt: String? = nil,
        externalUrl: String? = nil,
        imageUrl: String? = nil,
        memoryUrl: String? = nil,
        named: Bool? = nil,
        participants: [Person]? = nil,
        previewableAttachments: [PreviewableAttachment]? = nil,
        readAt: Date? = nil,
        subscriptionUrl: String? = nil,
        unreadAt: Date? = nil
    ) {
        self.appUrl = appUrl
        self.bookmarkUrl = bookmarkUrl
        self.bucketName = bucketName
        self.createdAt = createdAt
        self.creator = creator
        self.iconType = iconType
        self.id = id
        self.readableIdentifier = readableIdentifier
        self.readableSgid = readableSgid
        self.section = section
        self.subscribed = subscribed
        self.title = title
        self.type = type
        self.unreadCount = unreadCount
        self.unreadUrl = unreadUrl
        self.updatedAt = updatedAt
        self.avatarUrl = avatarUrl
        self.bubbleUpAt = bubbleUpAt
        self.bubbleUpUrl = bubbleUpUrl
        self.contentExcerpt = contentExcerpt
        self.externalUrl = externalUrl
        self.imageUrl = imageUrl
        self.memoryUrl = memoryUrl
        self.named = named
        self.participants = participants
        self.previewableAttachments = previewableAttachments
        self.readAt = readAt
        self.subscriptionUrl = subscriptionUrl
        self.unreadAt = unreadAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bookmarkUrl = try container.decode(String.self, forKey: "bookmarkUrl")
        self.bucketName = try container.decode(String.self, forKey: "bucketName")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.iconType = try container.decode(String.self, forKey: "iconType")
        self.id = try container.decode(Int.self, forKey: "id")
        self.readableIdentifier = try container.decode(String.self, forKey: "readableIdentifier")
        self.readableSgid = try container.decode(String.self, forKey: "readableSgid")
        self.section = try container.decode(String.self, forKey: "section")
        self.subscribed = try container.decode(Bool.self, forKey: "subscribed")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.unreadCount = try container.decode(Int32.self, forKey: "unreadCount")
        self.unreadUrl = try container.decode(String.self, forKey: "unreadUrl")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.avatarUrl = try container.decodeIfPresent(String.self, forKey: "avatarUrl")
        self.bubbleUpAt = try container.decodeWireInstantIfPresent(forKey: "bubbleUpAt")
        self.bubbleUpUrl = try container.decodeIfPresent(String.self, forKey: "bubbleUpUrl")
        self.contentExcerpt = try container.decodeIfPresent(String.self, forKey: "contentExcerpt")
        self.externalUrl = try container.decodeIfPresent(String.self, forKey: "externalUrl")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
        self.memoryUrl = try container.decodeIfPresent(String.self, forKey: "memoryUrl")
        self.named = try container.decodeIfPresent(Bool.self, forKey: "named")
        self.participants = try container.decodePeopleIfPresent([Person].self, forKey: "participants")
        self.previewableAttachments = try container.decodeIfPresent([PreviewableAttachment].self, forKey: "previewableAttachments")
        self.readAt = try container.decodeWireInstantIfPresent(forKey: "readAt")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.unreadAt = try container.decodeWireInstantIfPresent(forKey: "unreadAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encode(self.bucketName, forKey: "bucketName")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.iconType, forKey: "iconType")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.readableIdentifier, forKey: "readableIdentifier")
        try container.encode(self.readableSgid, forKey: "readableSgid")
        try container.encode(self.section, forKey: "section")
        try container.encode(self.subscribed, forKey: "subscribed")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.unreadCount, forKey: "unreadCount")
        try container.encode(self.unreadUrl, forKey: "unreadUrl")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.avatarUrl, forKey: "avatarUrl")
        try container.encodeWireInstantIfPresent(self.bubbleUpAt, forKey: "bubbleUpAt")
        try container.encodeIfPresent(self.bubbleUpUrl, forKey: "bubbleUpUrl")
        try container.encodeIfPresent(self.contentExcerpt, forKey: "contentExcerpt")
        try container.encodeIfPresent(self.externalUrl, forKey: "externalUrl")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
        try container.encodeIfPresent(self.memoryUrl, forKey: "memoryUrl")
        try container.encodeIfPresent(self.named, forKey: "named")
        try container.encodeIfPresent(self.participants, forKey: "participants")
        try container.encodeIfPresent(self.previewableAttachments, forKey: "previewableAttachments")
        try container.encodeWireInstantIfPresent(self.readAt, forKey: "readAt")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeWireInstantIfPresent(self.unreadAt, forKey: "unreadAt")
    }
}

extension BasecampNotification {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink { BookmarkLink(bookmarkUrl) }

    /// `bubble_up_url` as a typed `BubbleUpLink` (SPEC §24).
    public var bubbleUpLink: BubbleUpLink? { bubbleUpUrl.map(BubbleUpLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }

    /// `unread_url` as a typed `UnreadLink` (SPEC §24).
    public var unreadLink: UnreadLink { UnreadLink(unreadUrl) }
}
