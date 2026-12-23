// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedProject

/// A folder as the list returns it: the base shape, without expanded projects.
///
/// Deliberately distinct from FolderWithProjects. A single shape with an
/// optional `projects` member would make every list item declare a field the
/// list response never populates.
public struct Folder: Codable, Sendable {
    /// IDs of the projects filed into this folder. Same ids as `project_ids` on
    /// create, and the ids FolderWithProjects expands under `projects`.
    public let bucketIds: [Int]
    /// The viewer's colour customization for this folder; always emitted, `null`
    /// when unset. Required-and-nullable, like gauges_url.
    public let color: String?
    public let createdAt: Date
    /// The API's gauges list for this folder's projects (ListGauges, filtered by
    /// `bucket_ids`); always emitted, `null` when none of them is gauged.
    /// `@required` models the presence — the nullability is layered on in the
    /// OpenAPI (smithy-build.json jsonAdd -> type: ["string","null"]), so Go types
    /// it *string because the value is nullable, not because the key is optional.
    public let gaugesUrl: String?
    public let id: Int
    /// The viewer's folder image; always emitted, `null` when unset. Read-only:
    /// there is no image create or update in v1. Required-and-nullable, like
    /// gauges_url.
    public let imageUrl: String?
    public let isEmojiOnlyName: Bool
    public let name: String
    public let starUrl: String
    /// Always the string `Stack` — the wire type kept its pre-rename name.
    public let type: String
    public let updatedAt: Date
    public let url: String
    /// True when the folder is pinned on the current user's home screen. Only
    /// GetHome's `stacks` carry it; ListFolders and the single-folder operations
    /// omit it.
    public var bookmarked: Bool?
    /// The same gauges as gauges_url, as a web page (Mission Control) on the web
    /// host, for a person to open; `null` when `gauges_url` is. Optional, unlike
    /// gauges_url, so a server from before bc3 sent it still reads: absent and
    /// `null` both mean there is no page to open. Last in the shape so Kotlin's
    /// positional constructor arguments keep their places.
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
