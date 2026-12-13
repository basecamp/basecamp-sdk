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

public struct CreateWebhookRequest: Codable, Sendable {
    public var active: Bool?
    public let payloadUrl: String
    public let types: [String]

    public init(active: Bool? = nil, payloadUrl: String, types: [String]) {
        self.active = active
        self.payloadUrl = payloadUrl
        self.types = types
    }
}
