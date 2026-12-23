// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// The writable calendar payload — the wire body is the nested
/// {calendar: {color}} envelope.
public struct CalendarAttributes: Codable, Sendable {
    /// One of: white, red, orange, yellow, green, blue, aqua, purple, gray,
    /// pink, brown.
    public let color: String

    public init(color: String) {
        self.color = color
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.color = try container.decode(String.self, forKey: "color")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.color, forKey: "color")
    }
}
