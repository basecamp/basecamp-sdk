// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The current user's bubble-up of one recording.
public struct BubbleUpStatus: Codable, Sendable {
    /// When a scheduled bubble-up resurfaces the recording. Always present;
    /// `null` when none is scheduled, including while it is bubbled up now.
    /// Required-presence with nullable value, like `Draft.scheduled_posting_at`.
    public let bubbleUpAt: Date?
    /// True while the recording is bubbled up for the current user.
    public let bubbled: Bool

    public init(bubbleUpAt: Date?, bubbled: Bool) {
        self.bubbleUpAt = bubbleUpAt
        self.bubbled = bubbled
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bubbleUpAt = try container.decodeWireInstantOrNull(forKey: "bubbleUpAt")
        self.bubbled = try container.decode(Bool.self, forKey: "bubbled")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.bubbleUpAt, forKey: "bubbleUpAt")
        try container.encode(self.bubbled, forKey: "bubbled")
    }
}
