// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct Upload: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let descriptionAttachments: [RichTextAttachment]
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var byteSize: Int?
    /// The upload's color label in Docs & Files: white, red, orange, yellow,
    /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
    /// no label (BC3 #14775).
    public var color: String?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var contentType: String?
    public var description: String?
    public var downloadUrl: String?
    public var filename: String?
    public var height: Int32?
    public var position: Int32?
    public var subscriptionUrl: String?
    public var width: Int32?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        descriptionAttachments: [RichTextAttachment],
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        byteSize: Int? = nil,
        color: String? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        contentType: String? = nil,
        description: String? = nil,
        downloadUrl: String? = nil,
        filename: String? = nil,
        height: Int32? = nil,
        position: Int32? = nil,
        subscriptionUrl: String? = nil,
        width: Int32? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.descriptionAttachments = descriptionAttachments
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.byteSize = byteSize
        self.color = color
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.contentType = contentType
        self.description = description
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.height = height
        self.position = position
        self.subscriptionUrl = subscriptionUrl
        self.width = width
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.descriptionAttachments = try container.decode([RichTextAttachment].self, forKey: "descriptionAttachments")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.parent = try container.decode(RecordingParent.self, forKey: "parent")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.downloadUrl = try container.decodeIfPresent(String.self, forKey: "downloadUrl")
        self.filename = try container.decodeIfPresent(String.self, forKey: "filename")
        self.height = try container.decodeDimensionIfPresent(forKey: "height")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
        self.width = try container.decodeDimensionIfPresent(forKey: "width")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.descriptionAttachments, forKey: "descriptionAttachments")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.downloadUrl, forKey: "downloadUrl")
        try container.encodeIfPresent(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.height, forKey: "height")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
        try container.encodeIfPresent(self.width, forKey: "width")
    }
}

extension Upload {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
