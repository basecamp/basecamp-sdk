// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct MoveRecordingToVaultRequest: Codable, Sendable {
    public let parentId: Int
    public var position: Int32?

    public init(parentId: Int, position: Int32? = nil) {
        self.parentId = parentId
        self.position = position
    }
}
