// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct MessageType: Codable, Sendable {
    public let createdAt: Date
    public let icon: String
    public let id: Int
    public let name: String
    public let updatedAt: Date

    public init(
        createdAt: Date,
        icon: String,
        id: Int,
        name: String,
        updatedAt: Date
    ) {
        self.createdAt = createdAt
        self.icon = icon
        self.id = id
        self.name = name
        self.updatedAt = updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.icon = try container.decode(String.self, forKey: "icon")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.icon, forKey: "icon")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
    }
}
