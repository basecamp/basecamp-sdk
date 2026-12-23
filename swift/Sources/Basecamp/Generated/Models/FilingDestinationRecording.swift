// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct FilingDestinationRecording: Codable, Sendable {
    public let appUrl: String
    public let id: Int
    /// The recordable type, such as `Kanban::Card`, `Todo` or `Message`.
    public let type: RecordingType
    public let url: String

    public init(
        appUrl: String,
        id: Int,
        type: RecordingType,
        url: String
    ) {
        self.appUrl = appUrl
        self.id = id
        self.type = type
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.type = try container.decode(RecordingType.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
    }
}
