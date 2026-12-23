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

/// Reference to a copied/moved recording in copy events.
public struct WebhookCopy: Codable, Sendable {
    public var appUrl: String?
    public var bucket: WebhookCopyBucket?
    public var id: Int?
    public var url: String?

    public init(
        appUrl: String? = nil,
        bucket: WebhookCopyBucket? = nil,
        id: Int? = nil,
        url: String? = nil
    ) {
        self.appUrl = appUrl
        self.bucket = bucket
        self.id = id
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.bucket = try container.decodeIfPresent(WebhookCopyBucket.self, forKey: "bucket")
        self.id = try container.decodeIfPresent(Int.self, forKey: "id")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.bucket, forKey: "bucket")
        try container.encodeIfPresent(self.id, forKey: "id")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
