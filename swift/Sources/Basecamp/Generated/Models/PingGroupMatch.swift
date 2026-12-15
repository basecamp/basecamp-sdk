// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct PingGroupMatch: Codable, Sendable {
    public let appUrl: String
    public let avatarUrl: String
    public let createdAt: Date
    public let id: Int
    public let named: Bool
    public let people: [Person]
    public let title: String
    public let updatedAt: Date
    public let url: String
    public var imageUrl: String?

    public init(
        appUrl: String,
        avatarUrl: String,
        createdAt: Date,
        id: Int,
        named: Bool,
        people: [Person],
        title: String,
        updatedAt: Date,
        url: String,
        imageUrl: String? = nil
    ) {
        self.appUrl = appUrl
        self.avatarUrl = avatarUrl
        self.createdAt = createdAt
        self.id = id
        self.named = named
        self.people = people
        self.title = title
        self.updatedAt = updatedAt
        self.url = url
        self.imageUrl = imageUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.avatarUrl = try container.decode(String.self, forKey: "avatarUrl")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.named = try container.decode(Bool.self, forKey: "named")
        self.people = try container.decodePeople([Person].self, forKey: "people")
        self.title = try container.decode(String.self, forKey: "title")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.url = try container.decode(String.self, forKey: "url")
        self.imageUrl = try container.decodeIfPresent(String.self, forKey: "imageUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.avatarUrl, forKey: "avatarUrl")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.named, forKey: "named")
        try container.encode(self.people, forKey: "people")
        try container.encode(self.title, forKey: "title")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.imageUrl, forKey: "imageUrl")
    }
}
