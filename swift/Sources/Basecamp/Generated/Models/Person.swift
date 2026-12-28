// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct Person: Codable, Sendable {
    public let id: FlexibleInt
    /// When the id arrives as a word (`"basecamp"`, `"campfire"`), `id` is 0 and this
    /// holds the word. Nil when the id is a number.
    public var systemLabel: String?
    public let name: String
    public var admin: Bool?
    public var attachableSgid: String?
    public var avatarUrl: String?
    public var bio: String?
    public var boss: PersonBoss?
    public var canAccessHillCharts: Bool?
    public var canAccessTimesheet: Bool?
    public var canManagePeople: Bool?
    public var canManageProjects: Bool?
    /// Whether this person's company has Pings turned on. It doesn't say whether
    /// you may ping them: `ListPingablePeople` lists the people you can.
    public var canPing: Bool?
    public var client: Bool?
    public var company: PersonCompany?
    public var createdAt: Date?
    public var emailAddress: String?
    public var employee: Bool?
    public var location: String?
    public var outOfOffice: PersonOutOfOffice?
    public var owner: Bool?
    public var personableType: String?
    /// Alias of `bio` introduced in BC5. BC3 emits both keys with identical content;
    /// older BC4 responses may omit `tagline`. Prefer `bio` for cross-version reads.
    public var tagline: String?
    /// The person's time zone, as an IANA name such as `America/Chicago`.
    public var timeZone: String?
    public var title: String?
    /// When the person was removed from the account. Absent for anyone who
    /// hasn't been.
    public var tombstonedAt: Date?
    public var updatedAt: Date?

    public init(
        id: FlexibleInt,
        name: String,
        admin: Bool? = nil,
        attachableSgid: String? = nil,
        avatarUrl: String? = nil,
        bio: String? = nil,
        boss: PersonBoss? = nil,
        canAccessHillCharts: Bool? = nil,
        canAccessTimesheet: Bool? = nil,
        canManagePeople: Bool? = nil,
        canManageProjects: Bool? = nil,
        canPing: Bool? = nil,
        client: Bool? = nil,
        company: PersonCompany? = nil,
        createdAt: Date? = nil,
        emailAddress: String? = nil,
        employee: Bool? = nil,
        location: String? = nil,
        outOfOffice: PersonOutOfOffice? = nil,
        owner: Bool? = nil,
        personableType: String? = nil,
        tagline: String? = nil,
        timeZone: String? = nil,
        title: String? = nil,
        tombstonedAt: Date? = nil,
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.admin = admin
        self.attachableSgid = attachableSgid
        self.avatarUrl = avatarUrl
        self.bio = bio
        self.boss = boss
        self.canAccessHillCharts = canAccessHillCharts
        self.canAccessTimesheet = canAccessTimesheet
        self.canManagePeople = canManagePeople
        self.canManageProjects = canManageProjects
        self.canPing = canPing
        self.client = client
        self.company = company
        self.createdAt = createdAt
        self.emailAddress = emailAddress
        self.employee = employee
        self.location = location
        self.outOfOffice = outOfOffice
        self.owner = owner
        self.personableType = personableType
        self.tagline = tagline
        self.timeZone = timeZone
        self.title = title
        self.tombstonedAt = tombstonedAt
        self.updatedAt = updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        let idReading = try container.decodePersonID(id: "id", systemLabel: "systemLabel", personableType: "personableType")
        self.id = idReading.id
        self.systemLabel = idReading.systemLabel
        self.name = try container.decode(String.self, forKey: "name")
        self.admin = try container.decodeIfPresent(Bool.self, forKey: "admin")
        self.attachableSgid = try container.decodeIfPresent(String.self, forKey: "attachableSgid")
        self.avatarUrl = try container.decodeIfPresent(String.self, forKey: "avatarUrl")
        self.bio = try container.decodeIfPresent(String.self, forKey: "bio")
        self.boss = try container.decodeIfPresent(PersonBoss.self, forKey: "boss")
        self.canAccessHillCharts = try container.decodeIfPresent(Bool.self, forKey: "canAccessHillCharts")
        self.canAccessTimesheet = try container.decodeIfPresent(Bool.self, forKey: "canAccessTimesheet")
        self.canManagePeople = try container.decodeIfPresent(Bool.self, forKey: "canManagePeople")
        self.canManageProjects = try container.decodeIfPresent(Bool.self, forKey: "canManageProjects")
        self.canPing = try container.decodeIfPresent(Bool.self, forKey: "canPing")
        self.client = try container.decodeIfPresent(Bool.self, forKey: "client")
        self.company = try container.decodeIfPresent(PersonCompany.self, forKey: "company")
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: "createdAt")
        self.emailAddress = try container.decodeIfPresent(String.self, forKey: "emailAddress")
        self.employee = try container.decodeIfPresent(Bool.self, forKey: "employee")
        self.location = try container.decodeIfPresent(String.self, forKey: "location")
        self.outOfOffice = try container.decodeIfPresent(PersonOutOfOffice.self, forKey: "outOfOffice")
        self.owner = try container.decodeIfPresent(Bool.self, forKey: "owner")
        self.personableType = try container.decodeIfPresent(String.self, forKey: "personableType")
        self.tagline = try container.decodeIfPresent(String.self, forKey: "tagline")
        self.timeZone = try container.decodeIfPresent(String.self, forKey: "timeZone")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.tombstonedAt = try container.decodeWireInstantIfPresent(forKey: "tombstonedAt")
        self.updatedAt = try container.decodeWireInstantIfPresent(forKey: "updatedAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encodeIfPresent(self.systemLabel, forKey: "systemLabel")
        try container.encode(self.name, forKey: "name")
        try container.encodeIfPresent(self.admin, forKey: "admin")
        try container.encodeIfPresent(self.attachableSgid, forKey: "attachableSgid")
        try container.encodeIfPresent(self.avatarUrl, forKey: "avatarUrl")
        try container.encodeIfPresent(self.bio, forKey: "bio")
        try container.encodeIfPresent(self.boss, forKey: "boss")
        try container.encodeIfPresent(self.canAccessHillCharts, forKey: "canAccessHillCharts")
        try container.encodeIfPresent(self.canAccessTimesheet, forKey: "canAccessTimesheet")
        try container.encodeIfPresent(self.canManagePeople, forKey: "canManagePeople")
        try container.encodeIfPresent(self.canManageProjects, forKey: "canManageProjects")
        try container.encodeIfPresent(self.canPing, forKey: "canPing")
        try container.encodeIfPresent(self.client, forKey: "client")
        try container.encodeIfPresent(self.company, forKey: "company")
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: "createdAt")
        try container.encodeIfPresent(self.emailAddress, forKey: "emailAddress")
        try container.encodeIfPresent(self.employee, forKey: "employee")
        try container.encodeIfPresent(self.location, forKey: "location")
        try container.encodeIfPresent(self.outOfOffice, forKey: "outOfOffice")
        try container.encodeIfPresent(self.owner, forKey: "owner")
        try container.encodeIfPresent(self.personableType, forKey: "personableType")
        try container.encodeIfPresent(self.tagline, forKey: "tagline")
        try container.encodeIfPresent(self.timeZone, forKey: "timeZone")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeWireInstantIfPresent(self.tombstonedAt, forKey: "tombstonedAt")
        try container.encodeWireInstantIfPresent(self.updatedAt, forKey: "updatedAt")
    }
}

extension Person: ZeroPerson {
    package static var zero: Person { Person(id: 0, name: "") }
}
