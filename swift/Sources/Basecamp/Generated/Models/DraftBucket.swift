// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The project a draft lives in (drafts-specific projection: id, name, app_url).
public struct DraftBucket: Codable, Sendable {
    public let appUrl: String
    public let id: Int
    public let name: String

    public init(appUrl: String, id: Int, name: String) {
        self.appUrl = appUrl
        self.id = id
        self.name = name
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
    }
}
