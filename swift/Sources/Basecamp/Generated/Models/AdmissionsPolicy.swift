// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

/// Who may join a project without an invitation. Values from bc3
/// app/models/project/admissible.rb (`enum :admissions`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct AdmissionsPolicy: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `invite`
    public static let invite = AdmissionsPolicy(rawValue: "invite")
    /// `employee`
    public static let employee = AdmissionsPolicy(rawValue: "employee")
    /// `team`
    public static let team = AdmissionsPolicy(rawValue: "team")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [AdmissionsPolicy] = [
        .invite,
        .employee,
        .team,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "invite", "employee", "team": return true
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
