// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// A timeline event's project: id, name and its two URLs, without the type a
/// recording's bucket carries.
public struct TimelineBucket: Codable, Sendable {
    public let id: Int
    public let name: String
    public var appUrl: String?
    public var url: String?

    public init(
        id: Int,
        name: String,
        appUrl: String? = nil,
        url: String? = nil
    ) {
        self.id = id
        self.name = name
        self.appUrl = appUrl
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
