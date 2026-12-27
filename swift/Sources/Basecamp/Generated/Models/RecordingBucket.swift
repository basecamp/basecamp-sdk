// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct RecordingBucket: Codable, Sendable {
    public let id: Int
    public let name: String
    public let type: String
    /// The project's page on the web. Every recording in a current answer has
    /// it. It is absent from an answer cached before Basecamp sent it (December
    /// 27, 2026), from an older server, and from a bucket that only heads a list,
    /// such as a group of to-dos.
    public var appUrl: String?

    public init(
        id: Int,
        name: String,
        type: String,
        appUrl: String? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.appUrl = appUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.type = try container.decode(String.self, forKey: "type")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.type, forKey: "type")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
    }
}
