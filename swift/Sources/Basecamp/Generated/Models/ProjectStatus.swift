// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// A project's (or template's) status: BC3's bucket status. Values from bc3
/// app/models/bucket/status.rb (`enum_with_change_tracking :status`). The list
/// filter takes a narrower set (ProjectStatusFilter).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct ProjectStatus: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `active`
    public static let active = ProjectStatus(rawValue: "active")
    /// `drafted`
    public static let drafted = ProjectStatus(rawValue: "drafted")
    /// `archived`
    public static let archived = ProjectStatus(rawValue: "archived")
    /// `trashed`
    public static let trashed = ProjectStatus(rawValue: "trashed")
    /// `playgrounded`
    public static let playgrounded = ProjectStatus(rawValue: "playgrounded")
    /// `deleted`
    public static let deleted = ProjectStatus(rawValue: "deleted")
    /// `importing`
    public static let importing = ProjectStatus(rawValue: "importing")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [ProjectStatus] = [
        .active,
        .drafted,
        .archived,
        .trashed,
        .playgrounded,
        .deleted,
        .importing,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "active", "drafted", "archived", "trashed", "playgrounded", "deleted", "importing": return true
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
