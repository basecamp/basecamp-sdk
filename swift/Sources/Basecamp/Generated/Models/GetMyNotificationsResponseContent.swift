// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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
}
