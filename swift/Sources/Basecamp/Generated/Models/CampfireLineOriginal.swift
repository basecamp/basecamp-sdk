// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus

public struct CampfireLineOriginal: Codable, Sendable {
    public let appUrl: String
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let status: RecordingStatus
    public let title: String
    public let type: RecordingType
    public let url: String
    public var attachments: [CampfireLineAttachment]?
    public var content: String?
    public var excerpt: String?
    public var plainTextContent: String?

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
        plainTextContent: String? = nil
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
        self.plainTextContent = plainTextContent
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
        self.plainTextContent = try container.decodeIfPresent(String.self, forKey: "plainTextContent")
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
        try container.encodeIfPresent(self.plainTextContent, forKey: "plainTextContent")
    }
}
