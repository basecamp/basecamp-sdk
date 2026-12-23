// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The parent recording a draft is filed under (id, title, app_url).
public struct DraftParent: Codable, Sendable {
    public let appUrl: String
    public let id: Int
    public let title: String

    public init(appUrl: String, id: Int, title: String) {
        self.appUrl = appUrl
        self.id = id
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.title = try container.decode(String.self, forKey: "title")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.title, forKey: "title")
    }
}
