// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct Vault: Codable, Sendable {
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
    /// The folder's color label in Docs & Files: white, red, orange, yellow,
    /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
    /// no label (BC3 #14775).
    public var color: String?
    public var documentsCount: Int32?
    public var documentsUrl: String?
    public var parent: RecordingParent?
    public var position: Int32?
    public var uploadsCount: Int32?
    public var uploadsUrl: String?
    public var vaultsCount: Int32?
    public var vaultsUrl: String?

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
        color: String? = nil,
        documentsCount: Int32? = nil,
        documentsUrl: String? = nil,
        parent: RecordingParent? = nil,
        position: Int32? = nil,
        uploadsCount: Int32? = nil,
        uploadsUrl: String? = nil,
        vaultsCount: Int32? = nil,
        vaultsUrl: String? = nil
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
        self.color = color
        self.documentsCount = documentsCount
        self.documentsUrl = documentsUrl
        self.parent = parent
        self.position = position
        self.uploadsCount = uploadsCount
        self.uploadsUrl = uploadsUrl
        self.vaultsCount = vaultsCount
        self.vaultsUrl = vaultsUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.documentsCount = try container.decodeIfPresent(Int32.self, forKey: "documentsCount")
        self.documentsUrl = try container.decodeIfPresent(String.self, forKey: "documentsUrl")
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: "parent")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.uploadsCount = try container.decodeIfPresent(Int32.self, forKey: "uploadsCount")
        self.uploadsUrl = try container.decodeIfPresent(String.self, forKey: "uploadsUrl")
        self.vaultsCount = try container.decodeIfPresent(Int32.self, forKey: "vaultsCount")
        self.vaultsUrl = try container.decodeIfPresent(String.self, forKey: "vaultsUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.documentsCount, forKey: "documentsCount")
        try container.encodeIfPresent(self.documentsUrl, forKey: "documentsUrl")
        try container.encodeIfPresent(self.parent, forKey: "parent")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.uploadsCount, forKey: "uploadsCount")
        try container.encodeIfPresent(self.uploadsUrl, forKey: "uploadsUrl")
        try container.encodeIfPresent(self.vaultsCount, forKey: "vaultsCount")
        try container.encodeIfPresent(self.vaultsUrl, forKey: "vaultsUrl")
    }
}

extension Vault {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
