// @generated from OpenAPI spec — do not edit directly
import Foundation

/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes as `.unknown` with the raw string, never as an error,
/// and encodes back unchanged. `init(rawValue:)` never fails; `allKnown` lists
/// the values this SDK was generated with.
public enum ProjectConstructionStatus: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// `pending`
    case pending
    /// `processing`
    case processing
    /// `completed`
    case completed
    /// `failed`
    case failed
    /// A value outside the list above, kept exactly as the server sent it.
    case unknown(String)

    /// Every known case, in the order the spec lists them.
    public static let allKnown: [ProjectConstructionStatus] = [
        .pending,
        .processing,
        .completed,
        .failed,
    ]

    /// Never fails: a known value is its case, anything else is `.unknown`.
    public init(rawValue: String) {
        switch rawValue {
        case "pending": self = .pending
        case "processing": self = .processing
        case "completed": self = .completed
        case "failed": self = .failed
        default: self = .unknown(rawValue)
        }
    }

    /// The wire string.
    public var rawValue: String {
        switch self {
        case .pending: return "pending"
        case .processing: return "processing"
        case .completed: return "completed"
        case .failed: return "failed"
        case .unknown(let value): return value
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { ProjectConstructionStatus(rawValue: rawValue).isUnknownCase }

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

    public static func == (lhs: ProjectConstructionStatus, rhs: ProjectConstructionStatus) -> Bool { lhs.rawValue == rhs.rawValue }

    public func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }
}
