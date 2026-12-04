// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Message: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
    public let content: String
    public let contentAttachments: [RichTextAttachment]
    public let createdAt: Timestamp
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let parent: RecordingParent
    public let status: RecordingStatus
    public let subject: String
    public let title: String
    public let type: String
    public let updatedAt: Timestamp
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var category: MessageType?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var subscriptionUrl: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
        content: String,
        contentAttachments: [RichTextAttachment],
        createdAt: Timestamp,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        parent: RecordingParent,
        status: RecordingStatus,
        subject: String,
        title: String,
        type: String,
        updatedAt: Timestamp,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        category: MessageType? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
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
        self.subscriptionUrl = subscriptionUrl
    }
}
