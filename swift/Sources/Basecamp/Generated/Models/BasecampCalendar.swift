// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// A per-account calendar (wire type Calendar), keyed by its own bucket id.
public struct BasecampCalendar: Codable, Sendable {
    public let appUrl: String
    /// One of: white, red, orange, yellow, green, blue, aqua, purple, gray,
    /// pink, brown. Always sent, and `null` until someone picks a color.
    /// Required-and-nullable, like Folder.color.
    public let color: String?
    public let createdAt: Date
    public let id: Int
    public let name: String
    /// API URL of the calendar's underlying schedule resource.
    public let scheduleUrl: String
    public let type: String
    public let updatedAt: Date
    public let url: String

    public init(
        appUrl: String,
        color: String?,
        createdAt: Date,
        id: Int,
        name: String,
        scheduleUrl: String,
        type: String,
        updatedAt: Date,
        url: String
    ) {
        self.appUrl = appUrl
        self.color = color
        self.createdAt = createdAt
        self.id = id
        self.name = name
        self.scheduleUrl = scheduleUrl
        self.type = type
        self.updatedAt = updatedAt
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.color = try container.decode(String?.self, forKey: "color")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.scheduleUrl = try container.decode(String.self, forKey: "scheduleUrl")
        self.type = try container.decode(String.self, forKey: "type")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.color, forKey: "color")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.scheduleUrl, forKey: "scheduleUrl")
        try container.encode(self.type, forKey: "type")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
    }
}
