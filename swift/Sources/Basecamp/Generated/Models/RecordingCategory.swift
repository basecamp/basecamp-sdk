// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRichTextAttachment

public struct RecordingCategory: Codable, Sendable {
    public let id: Int
    public let name: String
    public var icon: String?

    public init(id: Int, name: String, icon: String? = nil) {
        self.id = id
        self.name = name
        self.icon = icon
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.icon = try container.decodeIfPresent(String.self, forKey: "icon")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encodeIfPresent(self.icon, forKey: "icon")
    }
}
