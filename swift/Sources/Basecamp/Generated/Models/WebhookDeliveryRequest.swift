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

public struct WebhookDeliveryRequest: Codable, Sendable {
    public var body: WebhookEvent?
    public var headers: WebhookHeadersMap?

    public init(body: WebhookEvent? = nil, headers: WebhookHeadersMap? = nil) {
        self.body = body
        self.headers = headers
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.body = try container.decodeIfPresent(WebhookEvent.self, forKey: "body")
        self.headers = try container.decodeIfPresent(WebhookHeadersMap.self, forKey: "headers")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.body, forKey: "body")
        try container.encodeIfPresent(self.headers, forKey: "headers")
    }
}
