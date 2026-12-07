// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Whether an embed's preview has been fetched. Values from bc3
/// app/models/embed.rb (`enum :status`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct EmbedStatus: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `pending`
    public static let pending = EmbedStatus(rawValue: "pending")
    /// `active`
    public static let active = EmbedStatus(rawValue: "active")
    /// `not_found`
    public static let notFound = EmbedStatus(rawValue: "not_found")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [EmbedStatus] = [
        .pending,
        .active,
        .notFound,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "pending", "active", "not_found": return true
        default: return false
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { !isKnown }

    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
