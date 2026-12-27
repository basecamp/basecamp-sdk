// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct Message: Codable, Sendable {
    /// The record's web address, to open in Basecamp or a browser.
    public let appUrl: String
    public let bucket: TodoBucket
    /// The body of the message, as HTML.
    public let content: String
    public let contentAttachments: [RichTextAttachment]
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let subject: String
    /// Same as `subject`.
    public let title: String
    public let type: String
    public let updatedAt: Date
    /// The record's address in the API: JSON, for the SDK. To open the record in
    /// Basecamp or a browser, use `app_url`.
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var category: RecordingCategory?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    /// Identifies the message's current subject and content: it changes when
    /// either is edited, and not for a comment, boost, pin, or a change of
    /// subscribers, status or category. Send it back with an update to have
    /// Basecamp refuse the update if someone edited the message in between
    /// (BC3 #15108). Opaque: compare for equality only.
    public var contentVersion: String?
    public var subscriptionUrl: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        content: String,
        contentAttachments: [RichTextAttachment],
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        subject: String,
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        category: RecordingCategory? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        contentVersion: String? = nil,
        subscriptionUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.content = content
        self.contentAttachments = contentAttachments
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.parent = parent
        self.status = status
        self.subject = subject
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.category = category
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.contentVersion = contentVersion
        self.subscriptionUrl = subscriptionUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bucket = try container.decode(TodoBucket.self, forKey: "bucket")
        self.content = try container.decode(String.self, forKey: "content")
        self.contentAttachments = try container.decode([RichTextAttachment].self, forKey: "contentAttachments")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.inheritsStatus = try container.decode(Bool.self, forKey: "inheritsStatus")
        self.parent = try container.decode(RecordingParent.self, forKey: "parent")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.subject = try container.decode(String.self, forKey: "subject")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.category = try container.decodeIfPresent(RecordingCategory.self, forKey: "category")
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: "commentsCount")
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: "commentsUrl")
        self.contentVersion = try container.decodeIfPresent(String.self, forKey: "contentVersion")
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: "subscriptionUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.content, forKey: "content")
        try container.encode(self.contentAttachments, forKey: "contentAttachments")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.inheritsStatus, forKey: "inheritsStatus")
        try container.encode(self.parent, forKey: "parent")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.subject, forKey: "subject")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.category, forKey: "category")
        try container.encodeIfPresent(self.commentsCount, forKey: "commentsCount")
        try container.encodeIfPresent(self.commentsUrl, forKey: "commentsUrl")
        try container.encodeIfPresent(self.contentVersion, forKey: "contentVersion")
        try container.encodeIfPresent(self.subscriptionUrl, forKey: "subscriptionUrl")
    }
}

extension Message {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
