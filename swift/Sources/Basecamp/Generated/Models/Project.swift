// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct Project: Codable, Sendable {
    public let appUrl: String
    public let createdAt: Date
    public let id: Int
    public let name: String
    public let status: ProjectStatus
    public let updatedAt: Date
    public let url: String
    /// True when the project is all-access for the current user: its access policy
    /// lets them join without an invitation, whether or not they have. False on an
    /// invite-only project, and for someone the policy leaves out. Absent on BC4.
    public var allAccess: Bool?
    public var bookmarkUrl: String?
    /// True when the project is pinned on the current user's home page at all,
    /// whether starred or filed into a stack.
    public var bookmarked: Bool?
    public var clientCompany: ClientCompany?
    public var clientsEnabled: Bool?
    /// Deprecated: This shape is deprecated since 2024-01: Use Client Visibility feature instead
    public var clientside: ClientSide?
    /// The current user's own color for the project on their home screen, which
    /// nobody else sees: white, red, orange, yellow, green, blue, aqua, purple,
    /// gray, pink or brown. Null when they haven't picked one, and always null for
    /// an agent. Not the `color` that CreateProject and UpdateProject set, which is
    /// the project's own and isn't returned.
    public var color: String?
    public var description: String?
    public var dock: [DockItem]?
    public var endDate: CalendarDate?
    public var logo: ProjectLogo?
    public var people: ProjectPeople?
    public var purpose: ProjectPurpose?
    /// Bucket stars collection for this project (`/buckets/{id}/stars.json`).
    public var starUrl: String?
    /// True only when the project carries a star on the current user's home page.
    public var starred: Bool?
    public var startDate: CalendarDate?
    /// True when the project's timesheet is turned on. The project timesheet
    /// report (GET /projects/{projectId}/timesheet.json) answers 404 until it is.
    public var timesheetEnabled: Bool?
    public var wallpaper: ProjectWallpaper?

    public init(
        appUrl: String,
        createdAt: Date,
        id: Int,
        name: String,
        status: ProjectStatus,
        updatedAt: Date,
        url: String,
        allAccess: Bool? = nil,
        bookmarkUrl: String? = nil,
        bookmarked: Bool? = nil,
        clientCompany: ClientCompany? = nil,
        clientsEnabled: Bool? = nil,
        clientside: ClientSide? = nil,
        color: String? = nil,
        description: String? = nil,
        dock: [DockItem]? = nil,
        endDate: CalendarDate? = nil,
        logo: ProjectLogo? = nil,
        people: ProjectPeople? = nil,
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
        self.allAccess = allAccess
        self.bookmarkUrl = bookmarkUrl
        self.bookmarked = bookmarked
        self.clientCompany = clientCompany
        self.clientsEnabled = clientsEnabled
        self.clientside = clientside
        self.color = color
        self.description = description
        self.dock = dock
        self.endDate = endDate
        self.logo = logo
        self.people = people
        self.purpose = purpose
        self.starUrl = starUrl
        self.starred = starred
        self.startDate = startDate
        self.timesheetEnabled = timesheetEnabled
        self.wallpaper = wallpaper
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.status = try container.decode(ProjectStatus.self, forKey: "status")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.allAccess = try container.decodeIfPresent(Bool.self, forKey: "allAccess")
        self.bookmarkUrl = try container.decodeIfPresent(String.self, forKey: "bookmarkUrl")
        self.bookmarked = try container.decodeIfPresent(Bool.self, forKey: "bookmarked")
        self.clientCompany = try container.decodeIfPresent(ClientCompany.self, forKey: "clientCompany")
        self.clientsEnabled = try container.decodeIfPresent(Bool.self, forKey: "clientsEnabled")
        self.clientside = try container.decodeIfPresent(ClientSide.self, forKey: "clientside")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.dock = try container.decodeIfPresent([DockItem].self, forKey: "dock")
        self.endDate = try container.decodeIfPresent(CalendarDate.self, forKey: "endDate")
        self.logo = try container.decodeIfPresent(ProjectLogo.self, forKey: "logo")
        self.people = try container.decodeIfPresent(ProjectPeople.self, forKey: "people")
        self.purpose = try container.decodeIfPresent(ProjectPurpose.self, forKey: "purpose")
        self.starUrl = try container.decodeIfPresent(String.self, forKey: "starUrl")
        self.starred = try container.decodeIfPresent(Bool.self, forKey: "starred")
        self.startDate = try container.decodeIfPresent(CalendarDate.self, forKey: "startDate")
        self.timesheetEnabled = try container.decodeIfPresent(Bool.self, forKey: "timesheetEnabled")
        self.wallpaper = try container.decodeIfPresent(ProjectWallpaper.self, forKey: "wallpaper")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.status, forKey: "status")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.allAccess, forKey: "allAccess")
        try container.encodeIfPresent(self.bookmarkUrl, forKey: "bookmarkUrl")
        try container.encodeIfPresent(self.bookmarked, forKey: "bookmarked")
        try container.encodeIfPresent(self.clientCompany, forKey: "clientCompany")
        try container.encodeIfPresent(self.clientsEnabled, forKey: "clientsEnabled")
        try container.encodeIfPresent(self.clientside, forKey: "clientside")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.dock, forKey: "dock")
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.logo, forKey: "logo")
        try container.encodeIfPresent(self.people, forKey: "people")
        try container.encodeIfPresent(self.purpose, forKey: "purpose")
        try container.encodeIfPresent(self.starUrl, forKey: "starUrl")
        try container.encodeIfPresent(self.starred, forKey: "starred")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
        try container.encodeIfPresent(self.timesheetEnabled, forKey: "timesheetEnabled")
        try container.encodeIfPresent(self.wallpaper, forKey: "wallpaper")
    }
}

extension Project {
    /// `bookmark_url` as a typed `BookmarkLink` (SPEC §24).
    public var bookmarkLink: BookmarkLink? { bookmarkUrl.map(BookmarkLink.init) }

    /// `star_url` as a typed `StarLink` (SPEC §24).
    public var starLink: StarLink? { starUrl.map(StarLink.init) }
}
