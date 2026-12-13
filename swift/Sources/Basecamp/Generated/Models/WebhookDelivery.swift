// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct WebhookDelivery: Codable, Sendable {
    public var createdAt: Date?
    public var id: Int?
    public var request: WebhookDeliveryRequest?
    public var response: WebhookDeliveryResponse?

    public init(
        createdAt: Date? = nil,
        id: Int? = nil,
        request: WebhookDeliveryRequest? = nil,
        response: WebhookDeliveryResponse? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.request = request
        self.response = response
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstantIfPresent(forKey: "createdAt")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.request = try container.decodeIfPresent(WebhookDeliveryRequest.self, forKey: "request")
        self.response = try container.decodeIfPresent(WebhookDeliveryResponse.self, forKey: "response")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstantIfPresent(self.createdAt, forKey: "createdAt")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.request, forKey: "request")
        try container.encodeIfPresent(self.response, forKey: "response")
    }
}
