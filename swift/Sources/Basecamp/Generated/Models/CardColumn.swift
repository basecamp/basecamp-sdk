// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedTodoBucket

public struct CardColumn: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    /// Cards archived in the column, on hold included (BC3 #14599).
    public var archivedCardsCount: Int32?
    public var bookmarkUrl: String?
    /// See `can_move`.
    public var canArchiveOrTrash: Bool?
    /// What the current user can do from this recording's menu in Basecamp
    /// (BC3 #14599). Emitted only by the endpoints whose view asks for it
    /// (`permissions: true`), such as this resource's own read. Absent
    /// elsewhere, so absence means "not reported", not "no".
    /// These answer for the user only, not for the recording's `status`.
    /// Only a column of type `Kanban::Column` carries these two; the triage,
    /// Not now and Done lists have neither.
    public var canMove: Bool?
    public var cardsCount: Int32?
    public var cardsUrl: String?
    public var color: String?
    /// How many comments the column has. The list partial renders the envelope
    /// without its comment keys, so a column has no `comments_count`.
    public var commentCount: Int32?
    /// Deprecated: This shape is deprecated since 2026-12: Never sent by Basecamp for a card column; read comment_count instead
    public var commentsCount: Int32?
    public var description: String?
    public var onHold: CardColumnOnHold?
    public var position: Int32?
    public var subscribers: [Person]?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        archivedCardsCount: Int32? = nil,
        bookmarkUrl: String? = nil,
        canArchiveOrTrash: Bool? = nil,
        canMove: Bool? = nil,
        cardsCount: Int32? = nil,
        cardsUrl: String? = nil,
        color: String? = nil,
        commentCount: Int32? = nil,
        commentsCount: Int32? = nil,
        description: String? = nil,
        onHold: CardColumnOnHold? = nil,
        position: Int32? = nil,
        subscribers: [Person]? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.archivedCardsCount = archivedCardsCount
        self.bookmarkUrl = bookmarkUrl
        self.canArchiveOrTrash = canArchiveOrTrash
        self.canMove = canMove
        self.cardsCount = cardsCount
        self.cardsUrl = cardsUrl
        self.color = color
        self.commentCount = commentCount
        self.commentsCount = commentsCount
        self.description = description
        self.onHold = onHold
        self.position = position
        self.subscribers = subscribers
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.parent = try container.decode(RecordingParent.self, forKey: "parent")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.archivedCardsCount = try container.decodeIfPresent(Int32.self, forKey: "archivedCardsCount")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.canArchiveOrTrash = try container.decodeIfPresent(Bool.self, forKey: "canArchiveOrTrash")
        self.canMove = try container.decodeIfPresent(Bool.self, forKey: "canMove")
        self.cardsCount = try container.decodeIfPresent(Int32.self, forKey: "cardsCount")
        self.cardsUrl = try container.decodeIfPresent(String.self, forKey: "cardsUrl")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.commentCount = try container.decodeIfPresent(Int32.self, forKey: "commentCount")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.onHold = try container.decodeIfPresent(CardColumnOnHold.self, forKey: "onHold")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.subscribers = try container.decodePeopleIfPresent([Person].self, forKey: "subscribers")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.archivedCardsCount, forKey: "archivedCardsCount")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.canArchiveOrTrash, forKey: "canArchiveOrTrash")
        try container.encodeIfPresent(self.canMove, forKey: "canMove")
        try container.encodeIfPresent(self.cardsCount, forKey: "cardsCount")
        try container.encodeIfPresent(self.cardsUrl, forKey: "cardsUrl")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.commentCount, forKey: "commentCount")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.onHold, forKey: "onHold")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.subscribers, forKey: "subscribers")
    }
}

extension CardColumn {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
