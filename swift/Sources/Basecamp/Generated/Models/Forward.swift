// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Forward: Codable, Sendable {
    public let appUrl: String
    public let bucket: TodoBucket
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
    public var content: String?
    public var from: String?
    public var repliesCount: Int32?
    public var repliesUrl: String?
    public var subscriptionUrl: String?

    public init(
        appUrl: String,
        bucket: TodoBucket,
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
        content: String? = nil,
        from: String? = nil,
        repliesCount: Int32? = nil,
        repliesUrl: String? = nil,
        subscriptionUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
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
        self.content = content
        self.from = from
        self.repliesCount = repliesCount
        self.repliesUrl = repliesUrl
        self.subscriptionUrl = subscriptionUrl
    }
}
