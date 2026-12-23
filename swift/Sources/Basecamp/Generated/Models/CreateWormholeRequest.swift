// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket
import BasecampSharedWormhole

public struct CreateWormholeRequest: Codable, Sendable {
    /// Id of the destination column (on another accessible card table) to link to.
    public let destinationRecordingId: Int

    public init(destinationRecordingId: Int) {
        self.destinationRecordingId = destinationRecordingId
    }
}
