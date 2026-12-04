// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Project: Codable, Sendable {
    public let appUrl: String
    public let createdAt: Timestamp
    public let id: Int
    public let name: String
    public let status: ProjectStatus
    public let updatedAt: Timestamp
    public let url: String
    public var bookmarkUrl: String?
    public var bookmarked: Bool?
    public var clientCompany: ClientCompany?
    public var clientsEnabled: Bool?
    /// Deprecated: This shape is deprecated since 2024-01: Use Client Visibility feature instead
    public var clientside: ClientSide?
    public var description: String?
    public var dock: [DockItem]?
    public var endDate: CalendarDate?
    public var logo: ProjectLogo?
    public var purpose: ProjectPurpose?
    public var starUrl: String?
    public var starred: Bool?
    public var startDate: CalendarDate?
    public var timesheetEnabled: Bool?
    public var wallpaper: ProjectWallpaper?

    public init(
        appUrl: String,
        createdAt: Timestamp,
        id: Int,
        name: String,
        status: ProjectStatus,
        updatedAt: Timestamp,
        url: String,
        bookmarkUrl: String? = nil,
        bookmarked: Bool? = nil,
        clientCompany: ClientCompany? = nil,
        clientsEnabled: Bool? = nil,
        clientside: ClientSide? = nil,
        description: String? = nil,
        dock: [DockItem]? = nil,
        endDate: CalendarDate? = nil,
        logo: ProjectLogo? = nil,
        purpose: ProjectPurpose? = nil,
        starUrl: String? = nil,
        starred: Bool? = nil,
        startDate: CalendarDate? = nil,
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
