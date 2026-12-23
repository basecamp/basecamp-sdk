// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedProject

/// One folder plus the projects grouped inside it, as get/create/update return it.
///
/// The `projects` entries are the shared project projection, minus the
/// `bookmarked` flag that only the projects index adds.
public struct FolderWithProjects: Codable, Sendable {
    /// IDs of the projects filed into this folder — the same set `projects`
    /// expands.
    public let bucketIds: [Int]
    /// The viewer's colour customization for this folder; always emitted, `null`
    /// when unset. Required-and-nullable.
    public let color: String?
    public let createdAt: Date
    /// The API's gauges list for this folder's projects; always emitted, `null`
    /// when none of them is gauged. Required-and-nullable (see Folder.gauges_url).
    public let gaugesUrl: String?
    public let id: Int
    /// The viewer's folder image; always emitted, `null` when unset. Read-only.
    /// Required-and-nullable.
    public let imageUrl: String?
    public let isEmojiOnlyName: Bool
    public let name: String
    /// The projects filed into this folder, expanded. Always emitted; empty for
    /// an empty folder.
    public let projects: [Project]
    public let starUrl: String
    /// Always the string `Stack` — the wire type kept its pre-rename name.
    public let type: String
    public let updatedAt: Date
    public let url: String
    /// The same gauges as gauges_url, as a web page (Mission Control); `null`
    /// when `gauges_url` is. Optional and last (see Folder.gauges_app_url).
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
        projects: [Project],
        starUrl: String,
        type: String,
        updatedAt: Date,
        url: String,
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
        self.projects = projects
        self.starUrl = starUrl
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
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
        self.projects = try container.decode([Project].self, forKey: "projects")
        self.starUrl = try container.decode(String.self, forKey: "starUrl")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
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
        try container.encode(self.projects, forKey: "projects")
        try container.encode(self.starUrl, forKey: "starUrl")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.gaugesAppUrl, forKey: "gaugesAppUrl")
    }
}

extension FolderWithProjects {
    /// `star_url` as a typed `StarLink` (SPEC §24).
    public var starLink: StarLink { StarLink(starUrl) }
}
