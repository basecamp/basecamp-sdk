// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct UpdateQuestionNotificationSettingsResponseContent: Codable, Sendable {
    public var responding: Bool?
    public var subscribed: Bool?

    public init(responding: Bool? = nil, subscribed: Bool? = nil) {
        self.responding = responding
        self.subscribed = subscribed
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.responding = try container.decodeIfPresent(Bool.self, forKey: "responding")
        self.subscribed = try container.decodeIfPresent(Bool.self, forKey: "subscribed")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.responding, forKey: "responding")
        try container.encodeIfPresent(self.subscribed, forKey: "subscribed")
    }
}
