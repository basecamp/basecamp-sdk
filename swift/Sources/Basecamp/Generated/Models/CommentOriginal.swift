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

/// The comment a reply quotes, as carried in a reply's `original`
/// (`comments/_original.json.jbuilder`). Not a full `Comment`: it has no
/// `parent`, `bucket`, `updated_at` or boosts, and never carries its own
/// `original`. `creator` has `id`, `name` and `avatar_url` only. The quoted
/// part, when there is one, is the reply's own `excerpt`.
public struct CommentOriginal: Codable, Sendable {
    public let appUrl: String
    public let content: String
    public let contentAttachments: [RichTextAttachment]
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let status: RecordingStatus
    public let url: String
    /// The quoted comment's title, such as `Re: We won Leto!` (BC3 #15104).
    public var title: String?
    /// `Comment` (BC3 #15104).
    public var type: RecordingType?

    public init(
        appUrl: String,
        content: String,
        contentAttachments: [RichTextAttachment],
        createdAt: Date,
        creator: Person,
        id: Int,
        status: RecordingStatus,
        url: String,
        title: String? = nil,
        type: RecordingType? = nil
    ) {
        self.appUrl = appUrl
        self.content = content
        self.contentAttachments = contentAttachments
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.status = status
        self.url = url
        self.title = title
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.content = try container.decode(String.self, forKey: "content")
        self.contentAttachments = try container.decode([RichTextAttachment].self, forKey: "contentAttachments")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.url = try container.decode(String.self, forKey: "url")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.type = try container.decodeIfPresent(RecordingType.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.content, forKey: "content")
        try container.encode(self.contentAttachments, forKey: "contentAttachments")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.type, forKey: "type")
    }
}
