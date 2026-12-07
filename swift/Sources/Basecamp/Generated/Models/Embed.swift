// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct Embed: Codable, Sendable {
    public let sgid: String
    public let status: EmbedStatus
    public let url: String
    public var content: String?
    public var contentType: String?
    public var imageUrl: String?
    public var type: String?

    public init(
        sgid: String,
        status: EmbedStatus,
        url: String,
        content: String? = nil,
        contentType: String? = nil,
        imageUrl: String? = nil,
        type: String? = nil
    ) {
        self.sgid = sgid
        self.status = status
        self.url = url
        self.content = content
        self.contentType = contentType
        self.imageUrl = imageUrl
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.sgid = try container.decode(String.self, forKey: "sgid")
        self.status = try container.decode(EmbedStatus.self, forKey: "status")
        self.url = try container.decode(String.self, forKey: "url")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
        self.type = try container.decodeIfPresent(String.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.sgid, forKey: "sgid")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
        try container.encodeIfPresent(self.type, forKey: "type")
    }
}
