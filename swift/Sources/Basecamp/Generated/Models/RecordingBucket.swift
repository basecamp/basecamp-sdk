// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct RecordingBucket: Codable, Sendable {
    public let id: Int
    public let name: String
    public let type: String

    public init(id: Int, name: String, type: String) {
        self.id = id
        self.name = name
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.type = try container.decode(String.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.type, forKey: "type")
    }
}
