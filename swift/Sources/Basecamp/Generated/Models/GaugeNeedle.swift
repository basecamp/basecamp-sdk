// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct GaugeNeedle: Codable, Sendable {
    public let commentCount: Int32
    public let createdAt: Date
    public let descriptionAttachments: [RichTextAttachment]
    public let id: Int
    public let updatedAt: Date
    public var appUrl: String?
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var bucket: RecordingBucket?
    public var color: String?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var creator: Person?
    public var description: String?
    public var inheritsStatus: Bool?
    public var parent: RecordingParent?
    public var position: Int32?
    public var status: RecordingStatus?
    public var subscriptionUrl: String?
    public var title: String?
    public var type: String?
    public var url: String?
    public var visibleToClients: Bool?

    public init(
        commentCount: Int32,
        createdAt: Date,
        descriptionAttachments: [RichTextAttachment],
        id: Int,
        updatedAt: Date,
        appUrl: String? = nil,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        bucket: RecordingBucket? = nil,
        color: String? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        creator: Person? = nil,
        description: String? = nil,
        inheritsStatus: Bool? = nil,
        parent: RecordingParent? = nil,
        position: Int32? = nil,
        status: RecordingStatus? = nil,
        subscriptionUrl: String? = nil,
        title: String? = nil,
        type: String? = nil,
        url: String? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.commentCount = commentCount
        self.createdAt = createdAt
        self.descriptionAttachments = descriptionAttachments
        self.id = id
        self.updatedAt = updatedAt
        self.appUrl = appUrl
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.bucket = bucket
        self.color = color
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.creator = creator
        self.description = description
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.position = position
        self.status = status
        self.subscriptionUrl = subscriptionUrl
        self.title = title
        self.type = type
        self.url = url
        self.visibleToClients = visibleToClients
    }

    enum CodingKeys: String, CodingKey {
        case commentCount
        case createdAt
        case descriptionAttachments
        case id
        case updatedAt
        case appUrl
        case bookmarkUrl
        case boostsCount
        case boostsUrl
        case bucket
        case color
        case commentsCount
        case commentsUrl
        case creator
        case description
        case inheritsStatus
        case parent
        case position
        case status
        case subscriptionUrl
        case title
        case type
        case url
        case visibleToClients
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.commentCount = try container.decode(Int32.self, forKey: .commentCount)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.descriptionAttachments = try container.decode([RichTextAttachment].self, forKey: .descriptionAttachments)
        self.id = try container.decode(Int.self, forKey: .id)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: .appUrl)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: .boostsCount)
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: .boostsUrl)
        self.bucket = try container.decodeIfPresent(RecordingBucket.self, forKey: .bucket)
        self.color = try container.decodeIfPresent(String.self, forKey: .color)
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: .commentsCount)
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: .commentsUrl)
        self.creator = try container.decodeIfPresent(Person.self, forKey: .creator)
        self.description = try container.decodeIfPresent(String.self, forKey: .description)
        self.inheritsStatus = try container.decodeIfPresent(Bool.self, forKey: .inheritsStatus)
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: .parent)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
        self.status = try container.decodeIfPresent(RecordingStatus.self, forKey: .status)
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: .subscriptionUrl)
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.type = try container.decodeIfPresent(String.self, forKey: .type)
        self.url = try container.decodeIfPresent(String.self, forKey: .url)
        self.visibleToClients = try container.decodeIfPresent(Bool.self, forKey: .visibleToClients)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.commentCount, forKey: .commentCount)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.descriptionAttachments, forKey: .descriptionAttachments)
        try container.encode(self.id, forKey: .id)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(self.appUrl, forKey: .appUrl)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.boostsCount, forKey: .boostsCount)
        try container.encodeIfPresent(self.boostsUrl, forKey: .boostsUrl)
        try container.encodeIfPresent(self.bucket, forKey: .bucket)
        try container.encodeIfPresent(self.color, forKey: .color)
        try container.encodeIfPresent(self.commentsCount, forKey: .commentsCount)
        try container.encodeIfPresent(self.commentsUrl, forKey: .commentsUrl)
        try container.encodeIfPresent(self.creator, forKey: .creator)
        try container.encodeIfPresent(self.description, forKey: .description)
        try container.encodeIfPresent(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encodeIfPresent(self.parent, forKey: .parent)
        try container.encodeIfPresent(self.position, forKey: .position)
        try container.encodeIfPresent(self.status, forKey: .status)
        try container.encodeIfPresent(self.subscriptionUrl, forKey: .subscriptionUrl)
        try container.encodeIfPresent(self.title, forKey: .title)
        try container.encodeIfPresent(self.type, forKey: .type)
        try container.encodeIfPresent(self.url, forKey: .url)
        try container.encodeIfPresent(self.visibleToClients, forKey: .visibleToClients)
    }
}

extension GaugeNeedle {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
