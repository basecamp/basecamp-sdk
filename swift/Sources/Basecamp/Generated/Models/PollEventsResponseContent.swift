// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct PollEventsResponseContent: Codable, Sendable {
    public let events: [FeedEvent]
    public let position: String
    public var next: String?

    public init(events: [FeedEvent], position: String, next: String? = nil) {
        self.events = events
        self.position = position
        self.next = next
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.events = try container.decode([FeedEvent].self, forKey: "events")
        self.position = try container.decode(String.self, forKey: "position")
        self.next = try container.decodeIfPresent(String.self, forKey: "next")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.events, forKey: "events")
        try container.encode(self.position, forKey: "position")
        try container.encodeIfPresent(self.next, forKey: "next")
    }
}
