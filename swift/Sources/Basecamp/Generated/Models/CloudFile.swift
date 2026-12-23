// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct CloudFile: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let createdAt: Date
    public let creator: Person
    public let descriptionAttachments: [RichTextAttachment]
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let service: CloudFileService
    public let status: RecordingStatus
    public let title: String
    public let type: String
    public let updatedAt: Date
    /// The link on the external service — NOT this record's API URL. The
    /// cloud_files jbuilder renders the shared recording partial first and then
    /// `json.(recording.recordable, :url, :service)`, which overwrites the
    /// recording's `url` key with the recordable's. `app_url` is still this
    /// record's Basecamp URL.
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    /// The cloud file's color label in Docs & Files: white, red, orange, yellow,
    /// green, blue, aqua, purple, gray, pink or brown. Null and white both mean
    /// no label (BC3 #14775).
    public var color: String?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var description: String?
    public var position: Int32?
    public var subscriptionUrl: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        createdAt: Date,
        creator: Person,
        descriptionAttachments: [RichTextAttachment],
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        service: CloudFileService,
        status: RecordingStatus,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        color: String? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        description: String? = nil,
        position: Int32? = nil,
        subscriptionUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.descriptionAttachments = descriptionAttachments
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.service = service
        self.status = status
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.color = color
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.description = description
        self.position = position
        self.subscriptionUrl = subscriptionUrl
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
        self.service = try container.decode(CloudFileService.self, forKey: "service")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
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
        try container.encode(self.service, forKey: "service")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.position, forKey: "position")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
    }
}

extension CloudFile {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
