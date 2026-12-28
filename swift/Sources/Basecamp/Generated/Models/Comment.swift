// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedBoost
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct Comment: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let content: String
    public let contentAttachments: [RichTextAttachment]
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
    public var bookmarkUrl: String?
    /// Every boost on the comment, oldest first. Sent only by the list of a
    /// recording's comments, where it is empty when there are none; everywhere
    /// else a comment has `boosts_count` and `boosts_url` alone
    /// (BC3 #14769).
    public var boosts: [Boost]?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    /// Identifies the comment's current content: it changes when that is edited,
    /// and not for a boost. Send it back with an update to have Basecamp refuse
    /// the update if someone edited the comment in between (BC3 #15264). Opaque:
    /// compare for equality only.
    public var contentVersion: String?
    /// The part of the quoted comment the reply picked out, as plain text.
    /// Present only when the reply was created with one; show it instead of the
    /// original's `content`.
    public var excerpt: String?
    public var original: CommentOriginal?
    /// The ID of the comment this one replies to (BC3 #14768). Absent when the
    /// comment is not a reply; kept after the quoted comment is deleted.
    public var originalId: Int?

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
        title: String,
        type: String,
        updatedAt: Date,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boosts: [Boost]? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        contentVersion: String? = nil,
        excerpt: String? = nil,
        original: CommentOriginal? = nil,
        originalId: Int? = nil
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
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.bookmarkUrl = bookmarkUrl
        self.boosts = boosts
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.contentVersion = contentVersion
        self.excerpt = excerpt
        self.original = original
        self.originalId = originalId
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
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.visibleToClients = try container.decode(Bool.self, forKey: "visibleToClients")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.boosts = try container.decodeIfPresent([Boost].self, forKey: "boosts")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.contentVersion = try container.decodeIfPresent(String.self, forKey: "contentVersion")
        self.excerpt = try container.decodeIfPresent(String.self, forKey: "excerpt")
        self.original = try container.decodeIfPresent(CommentOriginal.self, forKey: "original")
        self.originalId = try container.decodeIfPresent(Int.self, forKey: "originalId")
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
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encode(self.visibleToClients, forKey: "visibleToClients")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.boosts, forKey: "boosts")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.contentVersion, forKey: "contentVersion")
        try container.encodeIfPresent(self.excerpt, forKey: "excerpt")
        try container.encodeIfPresent(self.original, forKey: "original")
        try container.encodeIfPresent(self.originalId, forKey: "originalId")
    }
}

extension Comment {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }
}
