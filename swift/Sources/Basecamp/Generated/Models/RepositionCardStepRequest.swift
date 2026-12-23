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

public struct RepositionCardStepRequest: Codable, Sendable {
    /// The 1-based position to move it to (1 = top), the same `reposition_to`
    /// a to-do uses. bc3's doc said "Zero indexed" until BC3 #12659 corrected
    /// it; the server never was.
    public let position: Int32
    public let sourceId: Int

    public init(position: Int32, sourceId: Int) {
        self.position = position
        self.sourceId = sourceId
    }
}
