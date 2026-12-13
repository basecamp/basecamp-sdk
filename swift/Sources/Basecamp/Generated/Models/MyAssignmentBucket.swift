// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct MyAssignmentBucket: Codable, Sendable {
    public let id: Int
    public var appUrl: String?
    public var name: String?

    public init(id: Int, appUrl: String? = nil, name: String? = nil) {
        self.id = id
        self.appUrl = appUrl
        self.name = name
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.name = try container.decodeIfPresent(String.self, forKey: "name")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.name, forKey: "name")
    }
}
