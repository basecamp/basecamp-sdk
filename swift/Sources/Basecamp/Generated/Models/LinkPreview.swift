// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// What a web page says about itself.
public struct LinkPreview: Codable, Sendable {
    public let description: String
    public let title: String
    /// The page's own address for itself, or the one asked for when it gives no
    /// valid one.
    public let url: String
    /// Null when the page names no picture.
    public var image: String?

    public init(
        description: String,
        title: String,
        url: String,
        image: String? = nil
    ) {
        self.description = description
        self.title = title
        self.url = url
        self.image = image
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.description = try container.decode(String.self, forKey: "description")
        self.title = try container.decode(String.self, forKey: "title")
        self.url = try container.decode(String.self, forKey: "url")
        self.image = try container.decodeIfPresent(String.self, forKey: "image")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.description, forKey: "description")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.image, forKey: "image")
    }
}
