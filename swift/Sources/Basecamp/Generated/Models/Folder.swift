// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedProject

public struct Folder: Codable, Sendable {
    public let bucketIds: [Int]
    public let color: String?
    public let createdAt: Date
    public let gaugesUrl: String?
    public let id: Int
    public let imageUrl: String?
    public let isEmojiOnlyName: Bool
    public let name: String
    public let starUrl: String
    public let type: String
    public let updatedAt: Date
    public let url: String
    public var bookmarked: Bool?
    public var gaugesAppUrl: String?

    public init(
        bucketIds: [Int],
        color: String?,
        createdAt: Date,
        gaugesUrl: String?,
        id: Int,
        imageUrl: String?,
        isEmojiOnlyName: Bool,
        name: String,
        starUrl: String,
        type: String,
        updatedAt: Date,
        url: String,
        bookmarked: Bool? = nil,
        gaugesAppUrl: String? = nil
    ) {
        self.bucketIds = bucketIds
        self.color = color
        self.createdAt = createdAt
        self.gaugesUrl = gaugesUrl
        self.id = id
        self.imageUrl = imageUrl
        self.isEmojiOnlyName = isEmojiOnlyName
        self.name = name
        self.starUrl = starUrl
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
        self.bookmarked = bookmarked
        self.gaugesAppUrl = gaugesAppUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bucketIds = try container.decode([Int].self, forKey: "bucketIds")
        self.color = try container.decode(String?.self, forKey: "color")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.gaugesUrl = try container.decode(String?.self, forKey: "gaugesUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.imageUrl = try container.decode(String?.self, forKey: "imageUrl")
        self.isEmojiOnlyName = try container.decode(Bool.self, forKey: "isEmojiOnlyName")
        self.name = try container.decode(String.self, forKey: "name")
        self.starUrl = try container.decode(String.self, forKey: "starUrl")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.bookmarked = try container.decodeIfPresent(Bool.self, forKey: "bookmarked")
        self.gaugesAppUrl = try container.decodeIfPresent(String.self, forKey: "gaugesAppUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bucketIds, forKey: "bucketIds")
        try container.encode(self.color, forKey: "color")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.gaugesUrl, forKey: "gaugesUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.imageUrl, forKey: "imageUrl")
        try container.encode(self.isEmojiOnlyName, forKey: "isEmojiOnlyName")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.starUrl, forKey: "starUrl")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.bookmarked, forKey: "bookmarked")
        try container.encodeIfPresent(self.gaugesAppUrl, forKey: "gaugesAppUrl")
    }
}

extension Folder {
    /// `star_url` as a typed `StarLink` (SPEC §24).
    public var starLink: StarLink { StarLink(starUrl) }
}
