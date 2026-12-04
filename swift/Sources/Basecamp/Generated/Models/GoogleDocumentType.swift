// @generated from OpenAPI spec — do not edit directly
import Foundation

/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes as `.unknown` with the raw string, never as an error,
/// and encodes back unchanged. `init(rawValue:)` never fails; `allKnown` lists
/// the values this SDK was generated with.
public enum GoogleDocumentType: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// `doc`
    case doc
    /// `sheet`
    case sheet
    /// `slide`
    case slide
    /// `other`
    case other
    /// A value outside the list above, kept exactly as the server sent it.
    case unknown(String)

    /// Every known case, in the order the spec lists them.
    public static let allKnown: [GoogleDocumentType] = [
        .doc,
        .sheet,
        .slide,
        .other,
    ]

    /// Never fails: a known value is its case, anything else is `.unknown`.
    public init(rawValue: String) {
        switch rawValue {
        case "doc": self = .doc
        case "sheet": self = .sheet
        case "slide": self = .slide
        case "other": self = .other
        default: self = .unknown(rawValue)
        }
    }

    /// The wire string.
    public var rawValue: String {
        switch self {
        case .doc: return "doc"
        case .sheet: return "sheet"
        case .slide: return "slide"
        case .other: return "other"
        case .unknown(let value): return value
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { GoogleDocumentType(rawValue: rawValue).isUnknownCase }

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

    public static func == (lhs: GoogleDocumentType, rhs: GoogleDocumentType) -> Bool { lhs.rawValue == rhs.rawValue }

    public func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }
}
