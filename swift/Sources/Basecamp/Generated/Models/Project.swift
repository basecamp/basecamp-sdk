// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Project: Codable, Sendable {
    public let appUrl: String
    public let createdAt: String
    public let id: Int
    public let name: String
    public let status: String
    public let updatedAt: String
    public let url: String
    public var bookmarkUrl: String?
    public var bookmarked: Bool?
    public var clientCompany: ClientCompany?
    public var clientsEnabled: Bool?
    /// Deprecated: This shape is deprecated since 2024-01: Use Client Visibility feature instead
    public var clientside: ClientSide?
    public var description: String?
    public var dock: [DockItem]?
    public var endDate: String?
    public var logo: ProjectLogo?
    public var purpose: String?
    public var starUrl: String?
    public var starred: Bool?
    public var startDate: String?
    public var timesheetEnabled: Bool?
    public var wallpaper: ProjectWallpaper?

    public init(
        appUrl: String,
        createdAt: String,
        id: Int,
        name: String,
        status: String,
        updatedAt: String,
        url: String,
        bookmarkUrl: String? = nil,
        bookmarked: Bool? = nil,
        clientCompany: ClientCompany? = nil,
        clientsEnabled: Bool? = nil,
        clientside: ClientSide? = nil,
        description: String? = nil,
        dock: [DockItem]? = nil,
        endDate: String? = nil,
        logo: ProjectLogo? = nil,
        purpose: String? = nil,
        starUrl: String? = nil,
        starred: Bool? = nil,
        startDate: String? = nil,
        timesheetEnabled: Bool? = nil,
        wallpaper: ProjectWallpaper? = nil
    ) {
        self.appUrl = appUrl
        self.createdAt = createdAt
        self.id = id
        self.name = name
        self.status = status
        self.updatedAt = updatedAt
        self.url = url
        self.bookmarkUrl = bookmarkUrl
        self.bookmarked = bookmarked
        self.clientCompany = clientCompany
        self.clientsEnabled = clientsEnabled
        self.clientside = clientside
        self.description = description
        self.dock = dock
        self.endDate = endDate
        self.logo = logo
        self.purpose = purpose
        self.starUrl = starUrl
        self.starred = starred
        self.startDate = startDate
        self.timesheetEnabled = timesheetEnabled
        self.wallpaper = wallpaper
    }
}

extension Project {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `star_url` as a typed `StarLink` (SPEC §24).
    public var starLink: StarLink? { starUrl.map(StarLink.init) }
}
