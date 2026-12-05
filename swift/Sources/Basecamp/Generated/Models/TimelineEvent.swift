// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct TimelineEvent: Codable, Sendable {
    public var action: String?
    public var appUrl: String?
    public var attachments: [TimelineAttachment]?
    public var avatarsSample: [String]?
    public var bucket: TodoBucket?
    public var createdAt: Date?
    public var creator: Person?
    public var data: TimelineEventData?
    public var id: Int?
    public var kind: String?
    public var parentRecordingId: Int?
    public var summaryExcerpt: String?
    public var target: String?
    public var title: String?
    public var url: String?

    public init(
        action: String? = nil,
        appUrl: String? = nil,
        attachments: [TimelineAttachment]? = nil,
        avatarsSample: [String]? = nil,
        bucket: TodoBucket? = nil,
        createdAt: Date? = nil,
        creator: Person? = nil,
        data: TimelineEventData? = nil,
        id: Int? = nil,
        kind: String? = nil,
        parentRecordingId: Int? = nil,
        summaryExcerpt: String? = nil,
        target: String? = nil,
        title: String? = nil,
        url: String? = nil
    ) {
        self.action = action
        self.appUrl = appUrl
        self.attachments = attachments
        self.avatarsSample = avatarsSample
        self.bucket = bucket
        self.createdAt = createdAt
        self.creator = creator
        self.data = data
        self.id = id
        self.kind = kind
        self.parentRecordingId = parentRecordingId
        self.summaryExcerpt = summaryExcerpt
        self.target = target
        self.title = title
        self.url = url
    }

    enum CodingKeys: String, CodingKey {
        case action
        case appUrl
        case attachments
        case avatarsSample
        case bucket
        case createdAt
        case creator
        case data
        case id
        case kind
        case parentRecordingId
        case summaryExcerpt
        case target
        case title
        case url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.action = try container.decodeIfPresent(String.self, forKey: .action)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: .appUrl)
        self.attachments = try container.decodeIfPresent([TimelineAttachment].self, forKey: .attachments)
        self.avatarsSample = try container.decodeIfPresent([String].self, forKey: .avatarsSample)
        self.bucket = try container.decodeIfPresent(TodoBucket.self, forKey: .bucket)
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: .createdAt)
        self.creator = try container.decodeIfPresent(Person.self, forKey: .creator)
        self.data = try container.decodeIfPresent(TimelineEventData.self, forKey: .data)
        self.id = try container.decodeIfPresent(Int.self, forKey: .id)
        self.kind = try container.decodeIfPresent(String.self, forKey: .kind)
        self.parentRecordingId = try container.decodeIfPresent(Int.self, forKey: .parentRecordingId)
        self.summaryExcerpt = try container.decodeIfPresent(String.self, forKey: .summaryExcerpt)
        self.target = try container.decodeIfPresent(String.self, forKey: .target)
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.url = try container.decodeIfPresent(String.self, forKey: .url)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(self.action, forKey: .action)
        try container.encodeIfPresent(self.appUrl, forKey: .appUrl)
        try container.encodeIfPresent(self.attachments, forKey: .attachments)
        try container.encodeIfPresent(self.avatarsSample, forKey: .avatarsSample)
        try container.encodeIfPresent(self.bucket, forKey: .bucket)
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: .createdAt)
        try container.encodeIfPresent(self.creator, forKey: .creator)
        try container.encodeIfPresent(self.data, forKey: .data)
        try container.encodeIfPresent(self.id, forKey: .id)
        try container.encodeIfPresent(self.kind, forKey: .kind)
        try container.encodeIfPresent(self.parentRecordingId, forKey: .parentRecordingId)
        try container.encodeIfPresent(self.summaryExcerpt, forKey: .summaryExcerpt)
        try container.encodeIfPresent(self.target, forKey: .target)
        try container.encodeIfPresent(self.title, forKey: .title)
        try container.encodeIfPresent(self.url, forKey: .url)
    }
}
