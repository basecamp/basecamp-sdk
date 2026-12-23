// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct GaugeNeedlePayload: Codable, Sendable {
    /// Position of the needle (0-100)
    public let position: Int32
    /// Status color: green (default), yellow, or red
    public var color: String?
    /// Rich text (HTML) description of the progress update
    public var description: String?

    public init(position: Int32, color: String? = nil, description: String? = nil) {
        self.position = position
        self.color = color
        self.description = description
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.position = try container.decode(Int32.self, forKey: "position")
        self.color = try container.decodeIfPresent(String.self, forKey: "color")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.position, forKey: "position")
        try container.encodeIfPresent(self.color, forKey: "color")
        try container.encodeIfPresent(self.description, forKey: "description")
    }
}
