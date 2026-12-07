// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct GetMyNotificationsResponseContent: Codable, Sendable {
    public let bubbleUpsCount: Int32
    public let scheduledBubbleUpsCount: Int32
    public var bubbleUps: [BasecampNotification]?
    public var memories: [BasecampNotification]?
    public var reads: [BasecampNotification]?
    public var scheduledBubbleUps: [BasecampNotification]?
    public var unreads: [BasecampNotification]?

    public init(
        bubbleUpsCount: Int32,
        scheduledBubbleUpsCount: Int32,
        bubbleUps: [BasecampNotification]? = nil,
        memories: [BasecampNotification]? = nil,
        reads: [BasecampNotification]? = nil,
        scheduledBubbleUps: [BasecampNotification]? = nil,
        unreads: [BasecampNotification]? = nil
    ) {
        self.bubbleUpsCount = bubbleUpsCount
        self.scheduledBubbleUpsCount = scheduledBubbleUpsCount
        self.bubbleUps = bubbleUps
        self.memories = memories
        self.reads = reads
        self.scheduledBubbleUps = scheduledBubbleUps
        self.unreads = unreads
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bubbleUpsCount = try container.decode(Int32.self, forKey: "bubbleUpsCount")
        self.scheduledBubbleUpsCount = try container.decode(Int32.self, forKey: "scheduledBubbleUpsCount")
        self.bubbleUps = try container.decodeIfPresent([BasecampNotification].self, forKey: "bubbleUps")
        self.memories = try container.decodeIfPresent([BasecampNotification].self, forKey: "memories")
        self.reads = try container.decodeIfPresent([BasecampNotification].self, forKey: "reads")
        self.scheduledBubbleUps = try container.decodeIfPresent([BasecampNotification].self, forKey: "scheduledBubbleUps")
        self.unreads = try container.decodeIfPresent([BasecampNotification].self, forKey: "unreads")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bubbleUpsCount, forKey: "bubbleUpsCount")
        try container.encode(self.scheduledBubbleUpsCount, forKey: "scheduledBubbleUpsCount")
        try container.encodeIfPresent(self.bubbleUps, forKey: "bubbleUps")
        try container.encodeIfPresent(self.memories, forKey: "memories")
        try container.encodeIfPresent(self.reads, forKey: "reads")
        try container.encodeIfPresent(self.scheduledBubbleUps, forKey: "scheduledBubbleUps")
        try container.encodeIfPresent(self.unreads, forKey: "unreads")
    }
}
