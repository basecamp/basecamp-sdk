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

public struct WebhookDeliveryResponse: Codable, Sendable {
    public var code: Int32?
    public var headers: WebhookHeadersMap?
    public var message: String?

    public init(code: Int32? = nil, headers: WebhookHeadersMap? = nil, message: String? = nil) {
        self.code = code
        self.headers = headers
        self.message = message
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.code = try container.decodeIfPresent(Int32.self, forKey: "code")
        self.headers = try container.decodeIfPresent(WebhookHeadersMap.self, forKey: "headers")
        self.message = try container.decodeIfPresent(String.self, forKey: "message")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.code, forKey: "code")
        try container.encodeIfPresent(self.headers, forKey: "headers")
        try container.encodeIfPresent(self.message, forKey: "message")
    }
}
