// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

public struct CreateDoorPayload: Codable, Sendable {
    public let service: String
    public let url: String
    public var description: String?
    public var title: String?

    public init(
        service: String,
        url: String,
        description: String? = nil,
        title: String? = nil
    ) {
        self.service = service
        self.url = url
        self.description = description
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.service = try container.decode(String.self, forKey: "service")
        self.url = try container.decode(String.self, forKey: "url")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.service, forKey: "service")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.title, forKey: "title")
    }
}
