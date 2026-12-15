// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct FirstWeekDay: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `Sunday`
    public static let sunday = FirstWeekDay(rawValue: "Sunday")
    /// `Monday`
    public static let monday = FirstWeekDay(rawValue: "Monday")
    /// `Tuesday`
    public static let tuesday = FirstWeekDay(rawValue: "Tuesday")
    /// `Wednesday`
    public static let wednesday = FirstWeekDay(rawValue: "Wednesday")
    /// `Thursday`
    public static let thursday = FirstWeekDay(rawValue: "Thursday")
    /// `Friday`
    public static let friday = FirstWeekDay(rawValue: "Friday")
    /// `Saturday`
    public static let saturday = FirstWeekDay(rawValue: "Saturday")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [FirstWeekDay] = [
        .sunday,
        .monday,
        .tuesday,
        .wednesday,
        .thursday,
        .friday,
        .saturday,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday": return true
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
