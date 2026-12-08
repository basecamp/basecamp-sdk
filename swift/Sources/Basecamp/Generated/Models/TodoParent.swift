// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodoBucket

public struct TodoParent: Codable, Sendable {
    public let appUrl: String
    public let id: Int
    public let title: String
    public let type: RecordingType
    public let url: String

    public init(
        appUrl: String,
        id: Int,
        title: String,
        type: RecordingType,
        url: String
    ) {
        self.appUrl = appUrl
        self.id = id
        self.title = title
        self.type = type
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.id = try container.decode(Int.self, forKey: "id")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(RecordingType.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
    }
}
