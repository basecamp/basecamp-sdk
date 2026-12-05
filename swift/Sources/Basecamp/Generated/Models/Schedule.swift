// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct Schedule: Codable, Sendable {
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
    public var bookmarkUrl: String?
    public var entriesCount: Int32?
    public var entriesUrl: String?
    public var includeDueAssignments: Bool?
    public var position: Int32?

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
        bookmarkUrl: String? = nil,
        entriesCount: Int32? = nil,
        entriesUrl: String? = nil,
        includeDueAssignments: Bool? = nil,
        position: Int32? = nil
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
        self.entriesCount = entriesCount
        self.entriesUrl = entriesUrl
        self.includeDueAssignments = includeDueAssignments
        self.position = position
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
        case bookmarkUrl
        case entriesCount
        case entriesUrl
        case includeDueAssignments
        case position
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
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.entriesCount = try container.decodeIfPresent(Int32.self, forKey: .entriesCount)
        self.entriesUrl = try container.decodeIfPresent(String.self, forKey: .entriesUrl)
        self.includeDueAssignments = try container.decodeIfPresent(Bool.self, forKey: .includeDueAssignments)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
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
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.entriesCount, forKey: .entriesCount)
        try container.encodeIfPresent(self.entriesUrl, forKey: .entriesUrl)
        try container.encodeIfPresent(self.includeDueAssignments, forKey: .includeDueAssignments)
        try container.encodeIfPresent(self.position, forKey: .position)
    }
}

extension Schedule {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
