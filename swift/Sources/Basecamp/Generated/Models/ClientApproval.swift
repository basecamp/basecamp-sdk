// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ClientApproval: Codable, Sendable {
    public let appUrl: String
    public let bucket: RecordingBucket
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
    public var approvalStatus: String?
    public var approver: Person?
    public var bookmarkUrl: String?
    public var content: String?
    public var dueOn: CalendarDate?
    public var repliesCount: Int32?
    public var repliesUrl: String?
    public var responses: [ClientApprovalResponse]?
    public var subject: String?
    public var subscriptionUrl: String?

    public init(
        appUrl: String,
        bucket: RecordingBucket,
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
        approvalStatus: String? = nil,
        approver: Person? = nil,
        bookmarkUrl: String? = nil,
        content: String? = nil,
        dueOn: CalendarDate? = nil,
        repliesCount: Int32? = nil,
        repliesUrl: String? = nil,
        responses: [ClientApprovalResponse]? = nil,
        subject: String? = nil,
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
        self.title = title
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.visibleToClients = visibleToClients
        self.approvalStatus = approvalStatus
        self.approver = approver
        self.bookmarkUrl = bookmarkUrl
        self.content = content
        self.dueOn = dueOn
        self.repliesCount = repliesCount
        self.repliesUrl = repliesUrl
        self.responses = responses
        self.subject = subject
        self.subscriptionUrl = subscriptionUrl
    }

    enum CodingKeys: String, CodingKey {
        case appUrl
        case bucket
        case contentAttachments
        case createdAt
        case creator
        case id
        case inheritsStatus
        case parent
        case status
        case title
        case type
        case updatedAt
        case url
        case visibleToClients
        case approvalStatus
        case approver
        case bookmarkUrl
        case content
        case dueOn
        case repliesCount
        case repliesUrl
        case responses
        case subject
        case subscriptionUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.bucket = try container.decode(RecordingBucket.self, forKey: .bucket)
        self.contentAttachments = try container.decode([RichTextAttachment].self, forKey: .contentAttachments)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creator = try container.decode(Person.self, forKey: .creator)
        self.id = try container.decode(Int.self, forKey: .id)
        self.inheritsStatus = try container.decode(Bool.self, forKey: .inheritsStatus)
        self.parent = try container.decode(RecordingParent.self, forKey: .parent)
        self.status = try container.decode(RecordingStatus.self, forKey: .status)
        self.title = try container.decode(String.self, forKey: .title)
        self.type = try container.decode(String.self, forKey: .type)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
        self.url = try container.decode(String.self, forKey: .url)
        self.visibleToClients = try container.decode(Bool.self, forKey: .visibleToClients)
        self.approvalStatus = try container.decodeIfPresent(String.self, forKey: .approvalStatus)
        self.approver = try container.decodeIfPresent(Person.self, forKey: .approver)
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: .bookmarkUrl)
        self.content = try container.decodeIfPresent(String.self, forKey: .content)
        self.dueOn = try container.decodeIfPresent(CalendarDate.self, forKey: .dueOn)
        self.repliesCount = try container.decodeIfPresent(Int32.self, forKey: .repliesCount)
        self.repliesUrl = try container.decodeIfPresent(String.self, forKey: .repliesUrl)
        self.responses = try container.decodeIfPresent([ClientApprovalResponse].self, forKey: .responses)
        self.subject = try container.decodeIfPresent(String.self, forKey: .subject)
        self.subscriptionUrl = try container.decodeIfPresent(String.self, forKey: .subscriptionUrl)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.appUrl, forKey: .appUrl)
        try container.encode(self.bucket, forKey: .bucket)
        try container.encode(self.contentAttachments, forKey: .contentAttachments)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.creator, forKey: .creator)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encode(self.parent, forKey: .parent)
        try container.encode(self.status, forKey: .status)
        try container.encode(self.title, forKey: .title)
        try container.encode(self.type, forKey: .type)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
        try container.encode(self.url, forKey: .url)
        try container.encode(self.visibleToClients, forKey: .visibleToClients)
        try container.encodeIfPresent(self.approvalStatus, forKey: .approvalStatus)
        try container.encodeIfPresent(self.approver, forKey: .approver)
        try container.encodeIfPresent(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encodeIfPresent(self.content, forKey: .content)
        try container.encodeIfPresent(self.dueOn, forKey: .dueOn)
        try container.encodeIfPresent(self.repliesCount, forKey: .repliesCount)
        try container.encodeIfPresent(self.repliesUrl, forKey: .repliesUrl)
        try container.encodeIfPresent(self.responses, forKey: .responses)
        try container.encodeIfPresent(self.subject, forKey: .subject)
        try container.encodeIfPresent(self.subscriptionUrl, forKey: .subscriptionUrl)
    }
}

extension ClientApproval {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `subscription_url` as a typed `SubscriptionLink` (SPEC §24).
    public var subscriptionLink: SubscriptionLink? { subscriptionUrl.map(SubscriptionLink.init) }
}
