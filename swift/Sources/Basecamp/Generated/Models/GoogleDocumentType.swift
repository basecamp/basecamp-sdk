// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// One of "doc", "sheet", "slide", "other". Values from bc3
/// app/models/google_document.rb (`enum :document_type`). On the way in an
/// unrecognized value is rejected up front with a field-keyed 422
/// ({"errors": {"document_type": ["is not a valid document type"]}}) rather
/// than reaching validation.
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct GoogleDocumentType: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `doc`
    public static let doc = GoogleDocumentType(rawValue: "doc")
    /// `sheet`
    public static let sheet = GoogleDocumentType(rawValue: "sheet")
    /// `slide`
    public static let slide = GoogleDocumentType(rawValue: "slide")
    /// `other`
    public static let other = GoogleDocumentType(rawValue: "other")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [GoogleDocumentType] = [
        .doc,
        .sheet,
        .slide,
        .other,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "doc", "sheet", "slide", "other": return true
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
