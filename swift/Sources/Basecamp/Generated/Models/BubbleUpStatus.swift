// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct BubbleUpStatus: Codable, Sendable {
    public let bubbleUpAt: Date?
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
