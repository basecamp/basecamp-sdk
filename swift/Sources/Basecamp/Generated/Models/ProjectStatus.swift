// @generated from OpenAPI spec — do not edit directly
import Foundation

/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes as `.unknown` with the raw string, never as an error,
/// and encodes back unchanged. `init(rawValue:)` never fails; `allKnown` lists
/// the values this SDK was generated with.
public enum ProjectStatus: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// `active`
    case active
    /// `drafted`
    case drafted
    /// `archived`
    case archived
    /// `trashed`
    case trashed
    /// `playgrounded`
    case playgrounded
    /// `deleted`
    case deleted
    /// `importing`
    case importing
    /// A value outside the list above, kept exactly as the server sent it.
    case unknown(String)

    /// Every known case, in the order the spec lists them.
    public static let allKnown: [ProjectStatus] = [
        .active,
        .drafted,
        .archived,
        .trashed,
        .playgrounded,
        .deleted,
        .importing,
    ]

    /// Never fails: a known value is its case, anything else is `.unknown`.
    public init(rawValue: String) {
        switch rawValue {
        case "active": self = .active
        case "drafted": self = .drafted
        case "archived": self = .archived
        case "trashed": self = .trashed
        case "playgrounded": self = .playgrounded
        case "deleted": self = .deleted
        case "importing": self = .importing
        default: self = .unknown(rawValue)
        }
    }

    /// The wire string.
    public var rawValue: String {
        switch self {
        case .active: return "active"
        case .drafted: return "drafted"
        case .archived: return "archived"
        case .trashed: return "trashed"
        case .playgrounded: return "playgrounded"
        case .deleted: return "deleted"
        case .importing: return "importing"
        case .unknown(let value): return value
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { ProjectStatus(rawValue: rawValue).isUnknownCase }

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

    public static func == (lhs: ProjectStatus, rhs: ProjectStatus) -> Bool { lhs.rawValue == rhs.rawValue }

    public func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }
}
