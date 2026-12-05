// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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
}
