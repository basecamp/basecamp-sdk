// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

public struct UpdateDoorPayload: Codable, Sendable {
    public var description: String?
    public var service: String?
    public var title: String?
    public var url: String?

    public init(
        description: String? = nil,
        service: String? = nil,
        title: String? = nil,
        url: String? = nil
    ) {
        self.description = description
        self.service = service
        self.title = title
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.service = try container.decodeIfPresent(String.self, forKey: "service")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.service, forKey: "service")
        try container.encodeIfPresent(self.title, forKey: "title")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
