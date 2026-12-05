// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore
import BasecampMyAssignments
import BasecampPings

public struct NavigationPingUnread: Codable, Sendable {
    public let appUrl: String
    public let avatarUrl: String
    public let bookmarkUrl: String
    public let createdAt: Date
    public let id: Int
    public let links: PingLinks
    public let named: Bool
    public let people: [Person]
    public let roomUrl: String
    public let title: String
    public let updatedAt: Date
    public let url: String
    public var editTitleUrl: String?
    public var imageUrl: String?
    public var readAt: Date?
    public var textExcerpt: String?
    public var textExcerptAuthor: Person?
    public var unreadAt: Date?
    public var unreadCount: Int32?
    public var unreadUrl: String?

    public init(
        appUrl: String,
        avatarUrl: String,
        bookmarkUrl: String,
        createdAt: Date,
        id: Int,
        links: PingLinks,
        named: Bool,
        people: [Person],
        roomUrl: String,
        title: String,
        updatedAt: Date,
        url: String,
        editTitleUrl: String? = nil,
        imageUrl: String? = nil,
        readAt: Date? = nil,
        textExcerpt: String? = nil,
        textExcerptAuthor: Person? = nil,
        unreadAt: Date? = nil,
        unreadCount: Int32? = nil,
        unreadUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.avatarUrl = avatarUrl
        self.bookmarkUrl = bookmarkUrl
        self.createdAt = createdAt
        self.id = id
        self.links = links
        self.named = named
        self.people = people
        self.roomUrl = roomUrl
        self.title = title
        self.updatedAt = updatedAt
        self.url = url
        self.editTitleUrl = editTitleUrl
        self.imageUrl = imageUrl
        self.readAt = readAt
        self.textExcerpt = textExcerpt
        self.textExcerptAuthor = textExcerptAuthor
        self.unreadAt = unreadAt
        self.unreadCount = unreadCount
        self.unreadUrl = unreadUrl
    }

    enum CodingKeys: String, CodingKey {
        case appUrl
        case avatarUrl
        case bookmarkUrl
        case createdAt
        case id
        case links
        case named
        case people
        case roomUrl
        case title
        case updatedAt
        case url
        case editTitleUrl
        case imageUrl
        case readAt
        case textExcerpt
        case textExcerptAuthor
        case unreadAt
        case unreadCount
        case unreadUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.avatarUrl = try container.decode(String.self, forKey: .avatarUrl)
        self.bookmarkUrl = try container.decode(String.self, forKey: .bookmarkUrl)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.id = try container.decode(Int.self, forKey: .id)
        self.links = try container.decode(PingLinks.self, forKey: .links)
        self.named = try container.decode(Bool.self, forKey: .named)
        self.people = try container.decodePeople([Person].self, forKey: .people)
        self.roomUrl = try container.decode(String.self, forKey: .roomUrl)
        self.title = try container.decode(String.self, forKey: .title)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.url = try container.decode(String.self, forKey: .url)
        self.editTitleUrl = try container.decodeIfPresent(String.self, forKey: .editTitleUrl)
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: .imageUrl)
        self.readAt = try container.decodeWireInstantIfPresent(forKey: .readAt)
        self.textExcerpt = try container.decodeIfPresent(String.self, forKey: .textExcerpt)
        self.textExcerptAuthor = try container.decodeIfPresent(Person.self, forKey: .textExcerptAuthor)
        self.unreadAt = try container.decodeWireInstantIfPresent(forKey: .unreadAt)
        self.unreadCount = try container.decodeIfPresent(Int32.self, forKey: .unreadCount)
        self.unreadUrl = try container.decodeIfPresent(String.self, forKey: .unreadUrl)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.appUrl, forKey: .appUrl)
        try container.encode(self.avatarUrl, forKey: .avatarUrl)
        try container.encode(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.links, forKey: .links)
        try container.encode(self.named, forKey: .named)
        try container.encode(self.people, forKey: .people)
        try container.encode(self.roomUrl, forKey: .roomUrl)
        try container.encode(self.title, forKey: .title)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encode(self.url, forKey: .url)
        try container.encodeIfPresent(self.editTitleUrl, forKey: .editTitleUrl)
        try container.encodeIfPresent(self.imageUrl, forKey: .imageUrl)
        try container.encodeWireInstantIfPresent(self.readAt, forKey: .readAt)
        try container.encodeIfPresent(self.textExcerpt, forKey: .textExcerpt)
        try container.encodeIfPresent(self.textExcerptAuthor, forKey: .textExcerptAuthor)
        try container.encodeWireInstantIfPresent(self.unreadAt, forKey: .unreadAt)
        try container.encodeIfPresent(self.unreadCount, forKey: .unreadCount)
        try container.encodeIfPresent(self.unreadUrl, forKey: .unreadUrl)
    }
}

extension NavigationPingUnread {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink { BookmarkLink(bookmarkUrl) }

    /// `unread_url` as a typed `UnreadLink` (SPEC §24).
    public var unreadLink: UnreadLink? { unreadUrl.map(UnreadLink.init) }
}
