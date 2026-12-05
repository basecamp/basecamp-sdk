// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct Tool: Codable, Sendable {
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let visibleToClients: Bool
    public var appUrl: String?
    public var bookmarkUrl: String?
    public var bucket: RecordingBucket?
    public var enabled: Bool?
    public var name: String?
    public var parent: RecordingParent?
    public var position: Int32?
    public var status: RecordingStatus?
    public var subscriptionUrl: String?
    public var url: String?

    public init(
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        title: String,
        type: String,
        updatedAt: Date,
        visibleToClients: Bool,
        appUrl: String? = nil,
        bookmarkUrl: String? = nil,
        bucket: RecordingBucket? = nil,
        enabled: Bool? = nil,
        name: String? = nil,
        parent: RecordingParent? = nil,
        position: Int32? = nil,
        status: RecordingStatus? = nil,
        subscriptionUrl: String? = nil,
        url: String? = nil
    ) {
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.visibleToClients = visibleToClients
        self.appUrl = appUrl
        self.bookmarkUrl = bookmarkUrl
        self.bucket = bucket
        self.enabled = enabled
        self.name = name
        self.parent = parent
        self.position = position
        self.status = status
        self.subscriptionUrl = subscriptionUrl
        self.url = url
    }

    enum CodingKeys: String, CodingKey {
        case createdAt
        case creator
        case id
        case inheritsStatus
        case title
        case type
        case updatedAt
        case visibleToClients
        case appUrl
        case bookmarkUrl
        case bucket
        case enabled
        case name
        case parent
        case position
        case status
        case subscriptionUrl
        case url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creator = try container.decode(Person.self, forKey: .creator)
        self.id = try container.decode(Int.self, forKey: .id)
        self.inheritsStatus = try container.decode(Bool.self, forKey: .inheritsStatus)
        self.title = try container.decode(String.self, forKey: .title)
        self.type = try container.decode(String.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.visibleToClients = try container.decode(Bool.self, forKey: .visibleToClients)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: .appUrl)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.bucket = try container.decodeIfPresent(RecordingBucket.self, forKey: .bucket)
        self.enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled)
        self.name = try container.decodeIfPresent(String.self, forKey: .name)
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: .parent)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
        self.status = try container.decodeIfPresent(RecordingStatus.self, forKey: .status)
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: .subscriptionUrl)
        self.url = try container.decodeIfPresent(String.self, forKey: .url)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.creator, forKey: .creator)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.type, forKey: .type)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encode(self.visibleToClients, forKey: .visibleToClients)
        try container.encodeIfPresent(self.appUrl, forKey: .appUrl)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.bucket, forKey: .bucket)
        try container.encodeIfPresent(self.enabled, forKey: .enabled)
        try container.encodeIfPresent(self.name, forKey: .name)
        try container.encodeIfPresent(self.parent, forKey: .parent)
        try container.encodeIfPresent(self.position, forKey: .position)
        try container.encodeIfPresent(self.status, forKey: .status)
        try container.encodeIfPresent(self.subscriptionUrl, forKey: .subscriptionUrl)
        try container.encodeIfPresent(self.url, forKey: .url)
    }
}

extension Tool {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
