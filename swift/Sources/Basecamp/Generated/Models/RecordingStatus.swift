// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// A recording's status. Values from bc3 app/models/recording/status.rb
/// (`enum_with_change_tracking :status`). Every recording type shares it; the
/// list filters take a narrower set.
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct RecordingStatus: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `active`
    public static let active = RecordingStatus(rawValue: "active")
    /// `drafted`
    public static let drafted = RecordingStatus(rawValue: "drafted")
    /// `archived`
    public static let archived = RecordingStatus(rawValue: "archived")
    /// `trashed`
    public static let trashed = RecordingStatus(rawValue: "trashed")
    /// `deleted`
    public static let deleted = RecordingStatus(rawValue: "deleted")
    /// `copying`
    public static let copying = RecordingStatus(rawValue: "copying")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [RecordingStatus] = [
        .active,
        .drafted,
        .archived,
        .trashed,
        .deleted,
        .copying,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "active", "drafted", "archived", "trashed", "deleted", "copying": return true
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
