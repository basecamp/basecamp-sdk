// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct PollInboxResponseContent: Codable, Sendable {
    public let items: [InboxItem]
    public let position: String
    public var next: String?

    public init(items: [InboxItem], position: String, next: String? = nil) {
        self.items = items
        self.position = position
        self.next = next
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.items = try container.decode([InboxItem].self, forKey: "items")
        self.position = try container.decode(String.self, forKey: "position")
        self.next = try container.decodeIfPresent(String.self, forKey: "next")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.items, forKey: "items")
        try container.encode(self.position, forKey: "position")
        try container.encodeIfPresent(self.next, forKey: "next")
    }
}
