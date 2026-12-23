// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// One entry of a people picker, as bc3's `Autocompletables::PeopleSerializer`
/// renders it for the Pings picker (ListPingAutocompletables) and a project's
/// mention and assignee pickers (ListProjectAutocompletables). Which keys are
/// present depends on `type`; see ListPingAutocompletables.
public struct PingAutocompletable: Codable, Sendable {
    public let avatarUrl: String
    /// Display name. For a group or a named Ping it ends in the member count,
    /// `"Design (4)"`.
    public let name: String
    /// `person`, `group` or `circle`.
    public let type: String
    /// What a picker sends back: an integer person id for `person`, a string
    /// for `group` (`"1,2,3"`) and `circle` (`"circle:<id>"`). Raw JSON
    /// because its type changes with `type`.
    public let value: JSONValue
    /// Person only: true for an agent.
    public var agent: Bool?
    /// Person only.
    public var client: Bool?
    /// Person only; `null` when the person has no company.
    public var companyId: Int?
    /// Person only; `null` when the person has no company.
    public var companyName: String?
    /// Circle only: the names of the Ping's other people, comma-separated.
    public var description: String?
    /// Person only.
    public var employee: Bool?
    public var mentionable: PingAutocompletableMentionable?
    public var outOfOffice: PingAutocompletableOutOfOffice?
    /// 1 for people, 2 for groups and Pings; only with include_circle_entries.
    public var rank: Int32?
    /// Person only: `removed` for a deleted person, else absent.
    public var status: String?
    /// Circle only: the Ping's path in the web sidebar, not a full URL.
    public var url: String?

    public init(
        avatarUrl: String,
        name: String,
        type: String,
        value: JSONValue,
        agent: Bool? = nil,
        client: Bool? = nil,
        companyId: Int? = nil,
        companyName: String? = nil,
        description: String? = nil,
        employee: Bool? = nil,
        mentionable: PingAutocompletableMentionable? = nil,
        outOfOffice: PingAutocompletableOutOfOffice? = nil,
        rank: Int32? = nil,
        status: String? = nil,
        url: String? = nil
    ) {
        self.avatarUrl = avatarUrl
        self.name = name
        self.type = type
        self.value = value
        self.agent = agent
        self.client = client
        self.companyId = companyId
        self.companyName = companyName
        self.description = description
        self.employee = employee
        self.mentionable = mentionable
        self.outOfOffice = outOfOffice
        self.rank = rank
        self.status = status
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.avatarUrl = try container.decode(String.self, forKey: "avatarUrl")
        self.name = try container.decode(String.self, forKey: "name")
        self.type = try container.decode(String.self, forKey: "type")
        self.value = try container.decode(JSONValue.self, forKey: "value")
        self.agent = try container.decodeIfPresent(Bool.self, forKey: "agent")
        self.client = try container.decodeIfPresent(Bool.self, forKey: "client")
        self.companyId = try container.decodeIfPresent(Int.self, forKey: "companyId")
        self.companyName = try container.decodeIfPresent(String.self, forKey: "companyName")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.employee = try container.decodeIfPresent(Bool.self, forKey: "employee")
        self.mentionable = try container.decodeIfPresent(PingAutocompletableMentionable.self, forKey: "mentionable")
        self.outOfOffice = try container.decodeIfPresent(PingAutocompletableOutOfOffice.self, forKey: "outOfOffice")
        self.rank = try container.decodeIfPresent(Int32.self, forKey: "rank")
        self.status = try container.decodeIfPresent(String.self, forKey: "status")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.avatarUrl, forKey: "avatarUrl")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.value, forKey: "value")
        try container.encodeIfPresent(self.agent, forKey: "agent")
        try container.encodeIfPresent(self.client, forKey: "client")
        try container.encodeIfPresent(self.companyId, forKey: "companyId")
        try container.encodeIfPresent(self.companyName, forKey: "companyName")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.employee, forKey: "employee")
        try container.encodeIfPresent(self.mentionable, forKey: "mentionable")
        try container.encodeIfPresent(self.outOfOffice, forKey: "outOfOffice")
        try container.encodeIfPresent(self.rank, forKey: "rank")
        try container.encodeIfPresent(self.status, forKey: "status")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
