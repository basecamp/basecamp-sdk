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
    /// The destination vault. The recording's current vault keeps it where it is
    /// and changes only its position.
    public let parentId: Int
    /// 1-indexed position within the destination vault. Defaults to 1 (first); a
    /// position past the end places it last.
    public var position: Int32?

    public init(parentId: Int, position: Int32? = nil) {
        self.parentId = parentId
        self.position = position
    }
}
