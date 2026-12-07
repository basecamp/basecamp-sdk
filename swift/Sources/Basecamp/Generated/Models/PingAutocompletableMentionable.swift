// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct PingAutocompletableMentionable: Codable, Sendable {
    public let gid: String
    public let name: String
    public let sgid: String
    public let type: String

    public init(
        gid: String,
        name: String,
        sgid: String,
        type: String
    ) {
        self.gid = gid
        self.name = name
        self.sgid = sgid
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.gid = try container.decode(String.self, forKey: "gid")
        self.name = try container.decode(String.self, forKey: "name")
        self.sgid = try container.decode(String.self, forKey: "sgid")
        self.type = try container.decode(String.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.gid, forKey: "gid")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.sgid, forKey: "sgid")
        try container.encode(self.type, forKey: "type")
    }
}
