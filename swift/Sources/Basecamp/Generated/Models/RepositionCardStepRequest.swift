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
    public let position: Int32
    public let sourceId: Int

    public init(position: Int32, sourceId: Int) {
        self.position = position
        self.sourceId = sourceId
    }
}
