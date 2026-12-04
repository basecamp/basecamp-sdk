// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Recording: Codable, Sendable {
    public let appUrl: String
    public let bucket: RecordingBucket
    public let createdAt: Timestamp
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let status: RecordingStatus
    public let title: String
    public let type: RecordingType
    public let updatedAt: Timestamp
    public let url: String
    public let visibleToClients: Bool
    public var bookmarkUrl: String?
    public var boostsCount: Int32?
    public var boostsUrl: String?
    public var bubbleUpUrl: String?
    public var category: RecordingCategory?
    public var commentsCount: Int32?
    public var commentsUrl: String?
    public var content: String?
    public var contentAttachments: [RichTextAttachment]?
    public var description: String?
    public var descriptionAttachments: [RichTextAttachment]?
    public var from: String?
    public var groupOn: CalendarDate?
    public var parent: RecordingParent?
    public var position: Int32?
    public var repliesCount: Int32?
    public var repliesUrl: String?
    public var service: DoorService?
    public var subject: String?
    public var subscriptionUrl: String?
    public var subtasksCompletedCount: Int32?
    public var subtasksCount: Int32?
    public var subtasksUrl: String?

    public init(
        appUrl: String,
        bucket: RecordingBucket,
        createdAt: Timestamp,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        status: RecordingStatus,
        title: String,
        type: RecordingType,
        updatedAt: Timestamp,
        url: String,
        visibleToClients: Bool,
        bookmarkUrl: String? = nil,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        bubbleUpUrl: String? = nil,
        category: RecordingCategory? = nil,
        commentsCount: Int32? = nil,
        commentsUrl: String? = nil,
        content: String? = nil,
        contentAttachments: [RichTextAttachment]? = nil,
        description: String? = nil,
        descriptionAttachments: [RichTextAttachment]? = nil,
        from: String? = nil,
        groupOn: CalendarDate? = nil,
        parent: RecordingParent? = nil,
        position: Int32? = nil,
        repliesCount: Int32? = nil,
        repliesUrl: String? = nil,
        service: DoorService? = nil,
        subject: String? = nil,
        subscriptionUrl: String? = nil,
        subtasksCompletedCount: Int32? = nil,
        subtasksCount: Int32? = nil,
        subtasksUrl: String? = nil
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
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.bubbleUpUrl = bubbleUpUrl
        self.category = category
        self.commentsCount = commentsCount
        self.commentsUrl = commentsUrl
        self.content = content
        self.contentAttachments = contentAttachments
        self.description = description
        self.descriptionAttachments = descriptionAttachments
        self.from = from
        self.groupOn = groupOn
        self.parent = parent
        self.position = position
        self.repliesCount = repliesCount
        self.repliesUrl = repliesUrl
        self.service = service
        self.subject = subject
        self.subscriptionUrl = subscriptionUrl
        self.subtasksCompletedCount = subtasksCompletedCount
        self.subtasksCount = subtasksCount
        self.subtasksUrl = subtasksUrl
    }
}
