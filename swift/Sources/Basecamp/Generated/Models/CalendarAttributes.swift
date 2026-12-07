// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CalendarAttributes: Codable, Sendable {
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
