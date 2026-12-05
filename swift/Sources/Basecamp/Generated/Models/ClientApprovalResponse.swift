// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ClientApprovalResponse: Codable, Sendable {
    public var appUrl: String?
    public var approved: Bool?
    public var bookmarkUrl: String?
    public var bucket: RecordingBucket?
    public var content: String?
    public var createdAt: Date?
    public var creator: Person?
    public var id: Int?
    public var inheritsStatus: Bool?
    public var parent: RecordingParent?
    public var status: RecordingStatus?
    public var title: String?
    public var type: String?
    public var updatedAt: Date?
    public var visibleToClients: Bool?

    public init(
        appUrl: String? = nil,
        approved: Bool? = nil,
        bookmarkUrl: String? = nil,
        bucket: RecordingBucket? = nil,
        content: String? = nil,
        createdAt: Date? = nil,
        creator: Person? = nil,
        id: Int? = nil,
        inheritsStatus: Bool? = nil,
        parent: RecordingParent? = nil,
        status: RecordingStatus? = nil,
        title: String? = nil,
        type: String? = nil,
        updatedAt: Date? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.appUrl = appUrl
        self.approved = approved
        self.bookmarkUrl = bookmarkUrl
        self.bucket = bucket
        self.content = content
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.visibleToClients = visibleToClients
    }

    enum CodingKeys: String, CodingKey {
        case appUrl
        case approved
        case bookmarkUrl
        case bucket
        case content
        case createdAt
        case creator
        case id
        case inheritsStatus
        case parent
        case status
        case title
        case type
        case updatedAt
        case visibleToClients
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: .appUrl)
        self.approved = try container.decodeIfPresent(Bool.self, forKey: .approved)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.bucket = try container.decodeIfPresent(RecordingBucket.self, forKey: .bucket)
        self.content = try container.decodeIfPresent(String.self, forKey: .content)
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: .createdAt)
        self.creator = try container.decodeIfPresent(Person.self, forKey: .creator)
        self.id = try container.decodeIfPresent(Int.self, forKey: .id)
        self.inheritsStatus = try container.decodeIfPresent(Bool.self, forKey: .inheritsStatus)
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: .parent)
        self.status = try container.decodeIfPresent(RecordingStatus.self, forKey: .status)
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.type = try container.decodeIfPresent(String.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstantIfPresent(forKey: .updatedAt)
        self.visibleToClients = try container.decodeIfPresent(Bool.self, forKey: .visibleToClients)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(self.appUrl, forKey: .appUrl)
        try container.encodeIfPresent(self.approved, forKey: .approved)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.bucket, forKey: .bucket)
        try container.encodeIfPresent(self.content, forKey: .content)
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: .createdAt)
        try container.encodeIfPresent(self.creator, forKey: .creator)
        try container.encodeIfPresent(self.id, forKey: .id)
        try container.encodeIfPresent(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encodeIfPresent(self.parent, forKey: .parent)
        try container.encodeIfPresent(self.status, forKey: .status)
        try container.encodeIfPresent(self.title, forKey: .title)
        try container.encodeIfPresent(self.type, forKey: .type)
        try container.encodeWireInstantIfPresent(self.updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(self.visibleToClients, forKey: .visibleToClients)
    }
}

extension ClientApprovalResponse {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
