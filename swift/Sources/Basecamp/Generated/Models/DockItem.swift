// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct DockItem: Codable, Sendable {
    public let appUrl: String
    public let enabled: Bool
    public let id: Int
    public let name: String
    public let title: String
    public let url: String
    public var position: Int32?

    public init(
        appUrl: String,
        enabled: Bool,
        id: Int,
        name: String,
        title: String,
        url: String,
        position: Int32? = nil
    ) {
        self.appUrl = appUrl
        self.enabled = enabled
        self.id = id
        self.name = name
        self.title = title
        self.url = url
        self.position = position
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.enabled = try container.decode(Bool.self, forKey: "enabled")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.title = try container.decode(String.self, forKey: "title")
        self.url = try container.decode(String.self, forKey: "url")
        self.position = try container.decodeIfPresent(Int32.self, forKey: "position")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.enabled, forKey: "enabled")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.position, forKey: "position")
    }
}
