// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType

/// The line a reply quotes, as carried in a reply's `original`
/// (`chats/lines/_original.json.jbuilder`). Not a full `CampfireLine`: it has
/// no `parent`, `bucket` or `updated_at`, and never carries its own `original`.
public struct CampfireLineOriginal: Codable, Sendable {
    public let appUrl: String
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    /// The quoted line's recording status (`app/models/recording/status.rb`).
    public let status: RecordingStatus
    /// The quoted line as plain text, cut to its first 100 characters.
    public let title: String
    /// The quoted line's recordable type, one of the `Chat::Lines::*` kinds.
    public let type: RecordingType
    public let url: String
    public var attachments: [CampfireLineAttachment]?
    public var content: String?
    /// The part of the quoted line the reply picked out, as plain text. Present
    /// only when the reply was created with an `excerpt`.
    public var excerpt: String?
    /// The picture of a `/play` line whose sound has one, sent in place of
    /// `content`. Absent on every other line.
    public var imageUrl: String?
    /// The language of a code line, such as `ruby`. Absent on every other line.
    public var language: String?
    /// Search results only: the quoted line as plain text, up to 300
    /// characters, with no highlighting.
    public var plainTextContent: String?
    /// The sound a `/play` line plays. Absent on every other line.
    public var soundUrl: String?

    public init(
        appUrl: String,
        createdAt: Date,
        creator: Person,
        id: Int,
        status: RecordingStatus,
        title: String,
        type: RecordingType,
        url: String,
        attachments: [CampfireLineAttachment]? = nil,
        content: String? = nil,
        excerpt: String? = nil,
        imageUrl: String? = nil,
        language: String? = nil,
        plainTextContent: String? = nil,
        soundUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.status = status
        self.title = title
        self.type = type
        self.url = url
        self.attachments = attachments
        self.content = content
        self.excerpt = excerpt
        self.imageUrl = imageUrl
        self.language = language
        self.plainTextContent = plainTextContent
        self.soundUrl = soundUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.status = try container.decode(RecordingStatus.self, forKey: "status")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(RecordingType.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
        self.attachments = try container.decodeIfPresent([CampfireLineAttachment].self, forKey: "attachments")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.excerpt = try container.decodeIfPresent(String.self, forKey: "excerpt")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
        self.language = try container.decodeIfPresent(String.self, forKey: "language")
        self.plainTextContent = try container.decodeIfPresent(String.self, forKey: "plainTextContent")
        self.soundUrl = try container.decodeIfPresent(String.self, forKey: "soundUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.attachments, forKey: "attachments")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.excerpt, forKey: "excerpt")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
        try container.encodeIfPresent(self.language, forKey: "language")
        try container.encodeIfPresent(self.plainTextContent, forKey: "plainTextContent")
        try container.encodeIfPresent(self.soundUrl, forKey: "soundUrl")
    }
}
