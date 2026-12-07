// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct PingAutocompletable: Codable, Sendable {
    public let avatarUrl: String
    public let name: String
    public let type: String
    public let value: JSONValue
    public var agent: Bool?
    public var client: Bool?
    public var companyId: Int?
    public var companyName: String?
    public var description: String?
    public var employee: Bool?
    public var mentionable: PingAutocompletableMentionable?
    public var outOfOffice: PingAutocompletableOutOfOffice?
    public var rank: Int32?
    public var status: String?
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
