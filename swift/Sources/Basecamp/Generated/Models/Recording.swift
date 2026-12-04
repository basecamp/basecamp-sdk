// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Recording: Codable, Sendable {
    public let appUrl: String
    public let bucket: RecordingBucket
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let inheritsStatus: Bool
    public let status: RecordingStatus
    public let title: String
    public let type: RecordingType
    public let updatedAt: Date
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
        createdAt: Date,
        creator: Person,
        id: Int,
        inheritsStatus: Bool,
        status: RecordingStatus,
        title: String,
        type: RecordingType,
        updatedAt: Date,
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
        case boostsCount
        case boostsUrl
        case bubbleUpUrl
        case category
        case commentsCount
        case commentsUrl
        case content
        case contentAttachments
        case description
        case descriptionAttachments
        case from
        case groupOn
        case parent
        case position
        case repliesCount
        case repliesUrl
        case service
        case subject
        case subscriptionUrl
        case subtasksCompletedCount
        case subtasksCount
        case subtasksUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.bucket = try container.decode(RecordingBucket.self, forKey: .bucket)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creator = try container.decode(Person.self, forKey: .creator)
        self.id = try container.decode(Int.self, forKey: .id)
        self.inheritsStatus = try container.decode(Bool.self, forKey: .inheritsStatus)
        self.status = try container.decode(RecordingStatus.self, forKey: .status)
        self.title = try container.decode(String.self, forKey: .title)
        self.type = try container.decode(RecordingType.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.url = try container.decode(String.self, forKey: .url)
        self.visibleToClients = try container.decode(Bool.self, forKey: .visibleToClients)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: .boostsCount)
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: .boostsUrl)
        self.bubbleUpUrl = try container.decodeIfPresent(String.self, forKey: .bubbleUpUrl)
        self.category = try container.decodeIfPresent(RecordingCategory.self, forKey: .category)
        self.commentsCount = try container.decodeIfPresent(Int32.self, forKey: .commentsCount)
        self.commentsUrl = try container.decodeIfPresent(String.self, forKey: .commentsUrl)
        self.content = try container.decodeIfPresent(String.self, forKey: .content)
        self.contentAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: .contentAttachments)
        self.description = try container.decodeIfPresent(String.self, forKey: .description)
        self.descriptionAttachments = try container.decodeIfPresent([RichTextAttachment].self, forKey: .descriptionAttachments)
        self.from = try container.decodeIfPresent(String.self, forKey: .from)
        self.groupOn = try container.decodeIfPresent(CalendarDate.self, forKey: .groupOn)
        self.parent = try container.decodeIfPresent(RecordingParent.self, forKey: .parent)
        self.position = try container.decodeIfPresent(Int32.self, forKey: .position)
        self.repliesCount = try container.decodeIfPresent(Int32.self, forKey: .repliesCount)
        self.repliesUrl = try container.decodeIfPresent(String.self, forKey: .repliesUrl)
        self.service = try container.decodeIfPresent(DoorService.self, forKey: .service)
        self.subject = try container.decodeIfPresent(String.self, forKey: .subject)
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: .subscriptionUrl)
        self.subtasksCompletedCount = try container.decodeIfPresent(Int32.self, forKey: .subtasksCompletedCount)
        self.subtasksCount = try container.decodeIfPresent(Int32.self, forKey: .subtasksCount)
        self.subtasksUrl = try container.decodeIfPresent(String.self, forKey: .subtasksUrl)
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
        try container.encodeIfPresent(self.boostsCount, forKey: .boostsCount)
        try container.encodeIfPresent(self.boostsUrl, forKey: .boostsUrl)
        try container.encodeIfPresent(self.bubbleUpUrl, forKey: .bubbleUpUrl)
        try container.encodeIfPresent(self.category, forKey: .category)
        try container.encodeIfPresent(self.commentsCount, forKey: .commentsCount)
        try container.encodeIfPresent(self.commentsUrl, forKey: .commentsUrl)
        try container.encodeIfPresent(self.content, forKey: .content)
        try container.encodeIfPresent(self.contentAttachments, forKey: .contentAttachments)
        try container.encodeIfPresent(self.description, forKey: .description)
        try container.encodeIfPresent(self.descriptionAttachments, forKey: .descriptionAttachments)
        try container.encodeIfPresent(self.from, forKey: .from)
        try container.encodeIfPresent(self.groupOn, forKey: .groupOn)
        try container.encodeIfPresent(self.parent, forKey: .parent)
        try container.encodeIfPresent(self.position, forKey: .position)
        try container.encodeIfPresent(self.repliesCount, forKey: .repliesCount)
        try container.encodeIfPresent(self.repliesUrl, forKey: .repliesUrl)
        try container.encodeIfPresent(self.service, forKey: .service)
        try container.encodeIfPresent(self.subject, forKey: .subject)
        try container.encodeIfPresent(self.subscriptionUrl, forKey: .subscriptionUrl)
        try container.encodeIfPresent(self.subtasksCompletedCount, forKey: .subtasksCompletedCount)
        try container.encodeIfPresent(self.subtasksCount, forKey: .subtasksCount)
        try container.encodeIfPresent(self.subtasksUrl, forKey: .subtasksUrl)
    }
}

extension Recording {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `bubble_up_url` as a typed `BubbleUpLink` (SPEC §24).
    public var bubbleUpLink: BubbleUpLink? { bubbleUpUrl.map(BubbleUpLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
