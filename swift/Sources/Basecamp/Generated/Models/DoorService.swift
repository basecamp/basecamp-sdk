// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Metadata describing the recognized external service backing an external link
/// (`Door` recording): its display name, a canonical example URL, a short code,
/// the URL patterns Basecamp recognizes for it, and human supporting text. `code`
/// is `other` for a generic link.
public struct DoorService: Codable, Sendable {
    public var code: String?
    public var exampleUrl: String?
    public var name: String?
    public var supportingText: String?
    public var validPatterns: [String]?

    public init(
        code: String? = nil,
        exampleUrl: String? = nil,
        name: String? = nil,
        supportingText: String? = nil,
        validPatterns: [String]? = nil
    ) {
        self.code = code
        self.exampleUrl = exampleUrl
        self.name = name
        self.supportingText = supportingText
        self.validPatterns = validPatterns
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.code = try container.decodeIfPresent(String.self, forKey: "code")
        self.exampleUrl = try container.decodeIfPresent(String.self, forKey: "exampleUrl")
        self.name = try container.decodeIfPresent(String.self, forKey: "name")
        self.supportingText = try container.decodeIfPresent(String.self, forKey: "supportingText")
        self.validPatterns = try container.decodeIfPresent([String].self, forKey: "validPatterns")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.code, forKey: "code")
        try container.encodeIfPresent(self.exampleUrl, forKey: "exampleUrl")
        try container.encodeIfPresent(self.name, forKey: "name")
        try container.encodeIfPresent(self.supportingText, forKey: "supportingText")
        try container.encodeIfPresent(self.validPatterns, forKey: "validPatterns")
    }
}
