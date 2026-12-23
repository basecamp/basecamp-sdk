// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct GaugeNeedleUpdatePayload: Codable, Sendable {
    /// Rich text (HTML) description. Required: it is the only member bc3's
    /// update accepts (`needle_params.except(:color, :position)`), and
    /// `params.require(:gauge_needle)` rejects an empty wrapper as missing, so a
    /// payload without it is the same 400 as no wrapper at all.
    public let description: String

    public init(description: String) {
        self.description = description
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.description = try container.decode(String.self, forKey: "description")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.description, forKey: "description")
    }
}
