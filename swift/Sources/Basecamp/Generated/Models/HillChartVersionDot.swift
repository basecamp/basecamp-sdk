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

/// A todolist's place on the hill in one progress update.
public struct HillChartVersionDot: Codable, Sendable {
    public let color: String
    /// The todolist's full name at the time of the update.
    public let label: String
    /// Position on the same 0–100 scale as the hill chart's dots.
    public let position: Int32
    public var appUrl: String?
    /// The todolist's ID, or null when it has since been permanently deleted
    /// or moved to another project; `url` and `app_url` are then omitted.
    public var id: Int?
    public var url: String?

    public init(
        color: String,
        label: String,
        position: Int32,
        appUrl: String? = nil,
        id: Int? = nil,
        url: String? = nil
    ) {
        self.color = color
        self.label = label
        self.position = position
        self.appUrl = appUrl
        self.id = id
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.color = try container.decode(String.self, forKey: "color")
        self.label = try container.decode(String.self, forKey: "label")
        self.position = try container.decode(Int32.self, forKey: "position")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.color, forKey: "color")
        try container.encode(self.label, forKey: "label")
        try container.encode(self.position, forKey: "position")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
