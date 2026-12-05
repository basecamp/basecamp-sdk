// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct CardTable: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    public var archivedColumnsCount: Int32?
    public var bookmarkUrl: String?
    public var canMove: Bool?
    public var canSharePublicly: Bool?
    public var lists: [CardColumn]?
    public var parent: RecordingParent?
    public var position: Int32?
    public var publicLinkUrl: String?
    public var subscribers: [Person]?
    public var subscriptionUrl: String?
    public var wormholes: [Wormhole]?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        archivedColumnsCount: Int32? = nil,
        bookmarkUrl: String? = nil,
        canMove: Bool? = nil,
        canSharePublicly: Bool? = nil,
        lists: [CardColumn]? = nil,
        parent: RecordingParent? = nil,
        position: Int32? = nil,
        publicLinkUrl: String? = nil,
        subscribers: [Person]? = nil,
        subscriptionUrl: String? = nil,
        wormholes: [Wormhole]? = nil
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
        self.archivedColumnsCount = archivedColumnsCount
        self.bookmarkUrl = bookmarkUrl
        self.canMove = canMove
        self.canSharePublicly = canSharePublicly
        self.lists = lists
        self.parent = parent
        self.position = position
        self.publicLinkUrl = publicLinkUrl
        self.subscribers = subscribers
        self.subscriptionUrl = subscriptionUrl
        self.wormholes = wormholes
    }

    enum CodingKeys: String, CodingKey {
        case appUrl
        case bucket
        case createdAt
        case creator
        case id
        case inheritsStatus
        case status
        case title
        case type
        case updatedAt
        case url
        case visibleToClients
        case archivedColumnsCount
        case bookmarkUrl
        case canMove
        case canSharePublicly
        case lists
        case parent
        case position
        case publicLinkUrl
        case subscribers
        case subscriptionUrl
        case wormholes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.bucket = try container.decode(TodoBucket.self, forKey: .bucket)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creator = try container.decode(Person.self, forKey: .creator)
        self.id = try container.decode(Int.self, forKey: .id)
        self.inheritsStatus = try container.decode(Bool.self, forKey: .inheritsStatus)
        self.status = try container.decode(RecordingStatus.self, forKey: .status)
        self.title = try container.decode(String.self, forKey: .title)
        self.type = try container.decode(String.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.url = try container.decode(String.self, forKey: .url)
        self.visibleToClients = try container.decode(Bool.self, forKey: .visibleToClients)
        self.archivedColumnsCount = try container.decodeIfPresent(Int32.self, forKey: .archivedColumnsCount)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.canMove = try container.decodeIfPresent(Bool.self, forKey: .canMove)
        self.canSharePublicly = try container.decodeIfPresent(Bool.self, forKey: .canSharePublicly)
        self.lists = try container.decodeIfPresent([CardColumn].self, forKey: .lists)
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: .parent)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
        self.publicLinkUrl = try container.decodeIfPresent(String.self, forKey: .publicLinkUrl)
        self.subscribers = try container.decodePeopleIfPresent([Person].self, forKey: .subscribers)
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: .subscriptionUrl)
        self.wormholes = try container.decodeIfPresent([Wormhole].self, forKey: .wormholes)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.appUrl, forKey: .appUrl)
        try container.encode(self.bucket, forKey: .bucket)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.creator, forKey: .creator)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encode(self.status, forKey: .status)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.type, forKey: .type)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encode(self.url, forKey: .url)
        try container.encode(self.visibleToClients, forKey: .visibleToClients)
        try container.encodeIfPresent(self.archivedColumnsCount, forKey: .archivedColumnsCount)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.canMove, forKey: .canMove)
        try container.encodeIfPresent(self.canSharePublicly, forKey: .canSharePublicly)
        try container.encodeIfPresent(self.lists, forKey: .lists)
        try container.encodeIfPresent(self.parent, forKey: .parent)
        try container.encodeIfPresent(self.position, forKey: .position)
        try container.encodeIfPresent(self.publicLinkUrl, forKey: .publicLinkUrl)
        try container.encodeIfPresent(self.subscribers, forKey: .subscribers)
        try container.encodeIfPresent(self.subscriptionUrl, forKey: .subscriptionUrl)
        try container.encodeIfPresent(self.wormholes, forKey: .wormholes)
    }
}

extension CardTable {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
