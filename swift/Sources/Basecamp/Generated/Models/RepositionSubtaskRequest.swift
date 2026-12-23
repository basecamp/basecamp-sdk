// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedSubtask
import BasecampSharedTodoBucket

public struct RepositionSubtaskRequest: Codable, Sendable {
    /// The 1-based position to move it to
    public let position: Int32

    public init(position: Int32) {
        self.position = position
    }
}
