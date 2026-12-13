// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct MyAssignmentParent: Codable, Sendable {
    public let id: Int
    public var appUrl: String?
    public var title: String?

    public init(id: Int, appUrl: String? = nil, title: String? = nil) {
        self.id = id
        self.appUrl = appUrl
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.title, forKey: "title")
    }
}
