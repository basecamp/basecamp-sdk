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
    /// 1-based slot among the card table's columns, not counting Triage,
    /// Not Now or Done. 1 puts the column first; a slot past the last puts it
    /// last. Default: 1.
    public var position: Int32?
    /// The column to move.
    public let sourceId: Int
    /// The card table the column moves within: the same id as `cardTableId`.
    /// Basecamp refuses any other destination, a column included, with 422.
    public let targetId: Int

    public init(position: Int32? = nil, sourceId: Int, targetId: Int) {
        self.position = position
        self.sourceId = sourceId
        self.targetId = targetId
    }
}
