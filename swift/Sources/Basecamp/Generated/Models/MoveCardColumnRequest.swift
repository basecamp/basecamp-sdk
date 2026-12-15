// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCardColumn
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct MoveCardColumnRequest: Codable, Sendable {
    public var position: Int32?
    public let sourceId: Int
    public let targetId: Int

    public init(position: Int32? = nil, sourceId: Int, targetId: Int) {
        self.position = position
        self.sourceId = sourceId
        self.targetId = targetId
    }
}
