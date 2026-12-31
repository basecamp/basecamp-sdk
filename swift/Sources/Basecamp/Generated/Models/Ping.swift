// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

/// A Ping: a private conversation between people, held in its own bucket with
/// one Campfire. The Campfire's lines are read and written through the
/// Campfires service; `room_url` and `links.lines` name it.
public struct Ping: Codable, Sendable {
    public let appUrl: String
    public let avatarUrl: String
    public let bookmarkUrl: String
    public let createdAt: Date
    /// The Ping's id, which is also its bucket's id.
    public let id: Int
    public let links: PingLinks
    /// Whether someone gave the Ping a name.
    public let named: Bool
    /// The people in the Ping other than the caller; the caller alone when
    /// nobody else is in it.
    public let people: [Person]
    /// The Ping's Campfire (`/buckets/{bucketId}/chats/{campfireId}.json`).
    public let roomUrl: String
    /// The Ping's name for the caller: its given name when `named`, else the
    /// names of the other people in it.
    public let title: String
    public let updatedAt: Date
    public let url: String
    /// Present only when the Ping can be renamed: a group Ping, also when only
    /// one other person is left in it.
    public var editTitleUrl: String?
    /// The Ping's own image, present only when one was uploaded.
    public var imageUrl: String?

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
        imageUrl: String? = nil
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
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.avatarUrl = try container.decode(String.self, forKey: "avatarUrl")
        self.bookmarkUrl = try container.decode(String.self, forKey: "bookmarkUrl")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.links = try container.decode(PingLinks.self, forKey: "links")
        self.named = try container.decode(Bool.self, forKey: "named")
        self.people = try container.decodePeople([Person].self, forKey: "people")
        self.roomUrl = try container.decode(String.self, forKey: "roomUrl")
        self.title = try container.decode(String.self, forKey: "title")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.editTitleUrl = try container.decodeIfPresent(String.self, forKey: "editTitleUrl")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.avatarUrl, forKey: "avatarUrl")
        try container.encode(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.links, forKey: "links")
        try container.encode(self.named, forKey: "named")
        try container.encode(self.people, forKey: "people")
        try container.encode(self.roomUrl, forKey: "roomUrl")
        try container.encode(self.title, forKey: "title")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.editTitleUrl, forKey: "editTitleUrl")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
    }
}

extension Ping {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink { BookmarkLink(bookmarkUrl) }
}
