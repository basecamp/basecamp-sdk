// @generated from OpenAPI spec — do not edit directly
import Foundation

/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes as `.unknown` with the raw string, never as an error,
/// and encodes back unchanged. `init(rawValue:)` never fails; `allKnown` lists
/// the values this SDK was generated with.
public enum FirstWeekDay: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// `Sunday`
    case sunday
    /// `Monday`
    case monday
    /// `Tuesday`
    case tuesday
    /// `Wednesday`
    case wednesday
    /// `Thursday`
    case thursday
    /// `Friday`
    case friday
    /// `Saturday`
    case saturday
    /// A value outside the list above, kept exactly as the server sent it.
    case unknown(String)

    /// Every known case, in the order the spec lists them.
    public static let allKnown: [FirstWeekDay] = [
        .sunday,
        .monday,
        .tuesday,
        .wednesday,
        .thursday,
        .friday,
        .saturday,
    ]

    /// Never fails: a known value is its case, anything else is `.unknown`.
    public init(rawValue: String) {
        switch rawValue {
        case "Sunday": self = .sunday
        case "Monday": self = .monday
        case "Tuesday": self = .tuesday
        case "Wednesday": self = .wednesday
        case "Thursday": self = .thursday
        case "Friday": self = .friday
        case "Saturday": self = .saturday
        default: self = .unknown(rawValue)
        }
    }

    /// The wire string.
    public var rawValue: String {
        switch self {
        case .sunday: return "Sunday"
        case .monday: return "Monday"
        case .tuesday: return "Tuesday"
        case .wednesday: return "Wednesday"
        case .thursday: return "Thursday"
        case .friday: return "Friday"
        case .saturday: return "Saturday"
        case .unknown(let value): return value
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { FirstWeekDay(rawValue: rawValue).isUnknownCase }

    private var isUnknownCase: Bool {
        if case .unknown = self { return true }
        return false
    }

    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static func == (lhs: FirstWeekDay, rhs: FirstWeekDay) -> Bool { lhs.rawValue == rhs.rawValue }

    public func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }
}
