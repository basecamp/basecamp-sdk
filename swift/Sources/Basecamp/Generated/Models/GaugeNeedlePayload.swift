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
    public let position: Int32
    public var color: String?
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
