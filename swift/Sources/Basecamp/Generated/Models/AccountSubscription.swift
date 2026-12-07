// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct AccountSubscription: Codable, Sendable {
    public var clients: Bool?
    public var logo: Bool?
    public var projectLimit: Int32?
    public var properName: String?
    public var shortName: String?
    public var teams: Bool?
    public var templates: Bool?
    public var timesheet: Bool?

    public init(
        clients: Bool? = nil,
        logo: Bool? = nil,
        projectLimit: Int32? = nil,
        properName: String? = nil,
        shortName: String? = nil,
        teams: Bool? = nil,
        templates: Bool? = nil,
        timesheet: Bool? = nil
    ) {
        self.clients = clients
        self.logo = logo
        self.projectLimit = projectLimit
        self.properName = properName
        self.shortName = shortName
        self.teams = teams
        self.templates = templates
        self.timesheet = timesheet
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.clients = try container.decodeIfPresent(Bool.self, forKey: "clients")
        self.logo = try container.decodeIfPresent(Bool.self, forKey: "logo")
        self.projectLimit = try container.decodeIfPresent(Int32.self, forKey: "projectLimit")
        self.properName = try container.decodeIfPresent(String.self, forKey: "properName")
        self.shortName = try container.decodeIfPresent(String.self, forKey: "shortName")
        self.teams = try container.decodeIfPresent(Bool.self, forKey: "teams")
        self.templates = try container.decodeIfPresent(Bool.self, forKey: "templates")
        self.timesheet = try container.decodeIfPresent(Bool.self, forKey: "timesheet")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.clients, forKey: "clients")
        try container.encodeIfPresent(self.logo, forKey: "logo")
        try container.encodeIfPresent(self.projectLimit, forKey: "projectLimit")
        try container.encodeIfPresent(self.properName, forKey: "properName")
        try container.encodeIfPresent(self.shortName, forKey: "shortName")
        try container.encodeIfPresent(self.teams, forKey: "teams")
        try container.encodeIfPresent(self.templates, forKey: "templates")
        try container.encodeIfPresent(self.timesheet, forKey: "timesheet")
    }
}
