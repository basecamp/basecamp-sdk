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

public struct SetClientVisibilityRequest: Codable, Sendable {
    public let visibleToClients: Bool

    public init(visibleToClients: Bool) {
        self.visibleToClients = visibleToClients
    }
}
