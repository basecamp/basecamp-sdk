// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct CreatePersonRequest: Codable, Sendable {
    public let emailAddress: String
    public let name: String
    public var companyName: String?
    public var title: String?

    public init(
        emailAddress: String,
        name: String,
        companyName: String? = nil,
        title: String? = nil
    ) {
        self.emailAddress = emailAddress
        self.name = name
        self.companyName = companyName
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.emailAddress = try container.decode(String.self, forKey: "emailAddress")
        self.name = try container.decode(String.self, forKey: "name")
        self.companyName = try container.decodeIfPresent(String.self, forKey: "companyName")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.emailAddress, forKey: "emailAddress")
        try container.encode(self.name, forKey: "name")
        try container.encodeIfPresent(self.companyName, forKey: "companyName")
        try container.encodeIfPresent(self.title, forKey: "title")
    }
}
