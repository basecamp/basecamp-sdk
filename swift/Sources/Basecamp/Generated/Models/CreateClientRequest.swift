// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

/// A new client to invite. Unlike CreatePersonRequest, only the address is
/// required: bc3 defaults `name` to the email address when omitted.
public struct CreateClientRequest: Codable, Sendable {
    public let emailAddress: String
    public var companyName: String?
    public var name: String?
    public var title: String?

    public init(
        emailAddress: String,
        companyName: String? = nil,
        name: String? = nil,
        title: String? = nil
    ) {
        self.emailAddress = emailAddress
        self.companyName = companyName
        self.name = name
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.emailAddress = try container.decode(String.self, forKey: "emailAddress")
        self.companyName = try container.decodeIfPresent(String.self, forKey: "companyName")
        self.name = try container.decodeIfPresent(String.self, forKey: "name")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.emailAddress, forKey: "emailAddress")
        try container.encodeIfPresent(self.companyName, forKey: "companyName")
        try container.encodeIfPresent(self.name, forKey: "name")
        try container.encodeIfPresent(self.title, forKey: "title")
    }
}
