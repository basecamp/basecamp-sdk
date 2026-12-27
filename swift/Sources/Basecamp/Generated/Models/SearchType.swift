// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// A selectable search filter option. `key` is the value passed back as a
/// filter parameter (null represents the default "everything" option); `value`
/// is the human-readable label.
public struct SearchType: Codable, Sendable {
    /// Always present on the wire; `null` for the default "everything" option.
    /// `@required` models the presence; nullability of the value is layered on in
    /// the OpenAPI (smithy-build.json jsonAdd -> type: ["string", "null"]) since
    /// Smithy has no native required-and-nullable.
    public let key: String?
    public let value: String

    public init(key: String?, value: String) {
        self.key = key
        self.value = value
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.key = try container.decode(String?.self, forKey: "key")
        self.value = try container.decode(String.self, forKey: "value")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.key, forKey: "key")
        try container.encode(self.value, forKey: "value")
    }
}
