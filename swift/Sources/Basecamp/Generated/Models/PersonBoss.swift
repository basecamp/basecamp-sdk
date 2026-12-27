// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The person a personal agent works for. Basecamp shows their face on the
/// agent's avatar.
public struct PersonBoss: Codable, Sendable {
    public let id: Int
    public let name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
    }
}
