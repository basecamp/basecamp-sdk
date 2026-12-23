// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampFolders
import BasecampSharedAdmissionsPolicy
import BasecampSharedProject

/// One project in the directory, as bc3's
/// `api/projects/directories/_project.jbuilder` renders it plus the three
/// per-viewer keys `show.jbuilder` adds. A narrower projection than Project:
/// no timestamps, dock or people.
public struct ProjectDirectoryEntry: Codable, Sendable {
    public let appUrl: String
    public let bookmarkUrl: String
    /// True when the current user has starred the project, which pins it to
    /// their home screen. A project reached on Home only through a folder or a
    /// recent visit is false.
    public let bookmarked: Bool
    /// True when the current user is not on the project and could join it (an
    /// all-access project they can see but have not joined).
    public let canJoin: Bool
    /// The current user's colour for the project; always emitted, `null` when
    /// unset. Required-and-nullable, like Folder.color.
    public let color: String?
    public let id: Int
    public let name: String
    public let starUrl: String
    public let status: ProjectStatus
    /// The client company's name; present only on a client project that has one.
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

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.bookmarkUrl = try container.decode(String.self, forKey: "bookmarkUrl")
        self.bookmarked = try container.decode(Bool.self, forKey: "bookmarked")
        self.canJoin = try container.decode(Bool.self, forKey: "canJoin")
        self.color = try container.decode(String?.self, forKey: "color")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.starUrl = try container.decode(String.self, forKey: "starUrl")
        self.status = try container.decode(ProjectStatus.self, forKey: "status")
        self.clientName = try container.decodeIfPresent(String.self, forKey: "clientName")
        self.clientsEnabled = try container.decodeIfPresent(Bool.self, forKey: "clientsEnabled")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.purpose = try container.decodeIfPresent(ProjectPurpose.self, forKey: "purpose")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encode(self.bookmarked, forKey: "bookmarked")
        try container.encode(self.canJoin, forKey: "canJoin")
        try container.encode(self.color, forKey: "color")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.starUrl, forKey: "starUrl")
        try container.encode(self.status, forKey: "status")
        try container.encodeIfPresent(self.clientName, forKey: "clientName")
        try container.encodeIfPresent(self.clientsEnabled, forKey: "clientsEnabled")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.purpose, forKey: "purpose")
    }
}

extension ProjectDirectoryEntry {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink { BookmarkLink(bookmarkUrl) }

    /// `star_url` as a typed `StarLink` (SPEC §24).
    public var starLink: StarLink { StarLink(starUrl) }
}
