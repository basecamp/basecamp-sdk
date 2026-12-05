// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore
import BasecampFolders

public struct ProjectDirectoryEntry: Codable, Sendable {
    public let appUrl: String
    public let bookmarkUrl: String
    public let bookmarked: Bool
    public let canJoin: Bool
    public let color: String?
    public let id: Int
    public let name: String
    public let starUrl: String
    public let status: ProjectStatus
    public var clientName: String?
    public var clientsEnabled: Bool?
    public var description: String?
    public var purpose: ProjectPurpose?

    public init(
        appUrl: String,
        bookmarkUrl: String,
        bookmarked: Bool,
        canJoin: Bool,
        color: String?,
        id: Int,
        name: String,
        starUrl: String,
        status: ProjectStatus,
        clientName: String? = nil,
        clientsEnabled: Bool? = nil,
        description: String? = nil,
        purpose: ProjectPurpose? = nil
    ) {
        self.appUrl = appUrl
        self.bookmarkUrl = bookmarkUrl
        self.bookmarked = bookmarked
        self.canJoin = canJoin
        self.color = color
        self.id = id
        self.name = name
        self.starUrl = starUrl
        self.status = status
        self.clientName = clientName
        self.clientsEnabled = clientsEnabled
        self.description = description
        self.purpose = purpose
    }

    enum CodingKeys: String, CodingKey {
        case appUrl
        case bookmarkUrl
        case bookmarked
        case canJoin
        case color
        case id
        case name
        case starUrl
        case status
        case clientName
        case clientsEnabled
        case description
        case purpose
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.appUrl = try container.decode(String.self, forKey: .appUrl)
        self.bookmarkUrl = try container.decode(String.self, forKey: .bookmarkUrl)
        self.bookmarked = try container.decode(Bool.self, forKey: .bookmarked)
        self.canJoin = try container.decode(Bool.self, forKey: .canJoin)
        self.color = try container.decode(String?.self, forKey: .color)
        self.id = try container.decode(Int.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.starUrl = try container.decode(String.self, forKey: .starUrl)
        self.status = try container.decode(ProjectStatus.self, forKey: .status)
        self.clientName = try container.decodeIfPresent(String.self, forKey: .clientName)
        self.clientsEnabled = try container.decodeIfPresent(Bool.self, forKey: .clientsEnabled)
        self.description = try container.decodeIfPresent(String.self, forKey: .description)
        self.purpose = try container.decodeIfPresent(ProjectPurpose.self, forKey: .purpose)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.appUrl, forKey: .appUrl)
        try container.encode(self.bookmarkUrl, forKey: .bookmarkUrl)
        try container.encode(self.bookmarked, forKey: .bookmarked)
        try container.encode(self.canJoin, forKey: .canJoin)
        try container.encode(self.color, forKey: .color)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.name, forKey: .name)
        try container.encode(self.starUrl, forKey: .starUrl)
        try container.encode(self.status, forKey: .status)
        try container.encodeIfPresent(self.clientName, forKey: .clientName)
        try container.encodeIfPresent(self.clientsEnabled, forKey: .clientsEnabled)
        try container.encodeIfPresent(self.description, forKey: .description)
        try container.encodeIfPresent(self.purpose, forKey: .purpose)
    }
}

extension ProjectDirectoryEntry {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink { BookmarkLink(bookmarkUrl) }

    /// `star_url` as a typed `StarLink` (SPEC §24).
    public var starLink: StarLink { StarLink(starUrl) }
}
