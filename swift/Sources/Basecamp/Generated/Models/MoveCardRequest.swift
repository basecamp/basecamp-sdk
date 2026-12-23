// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCard
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodoBucket

public struct MoveCardRequest: Codable, Sendable {
    /// Any column in the card's project, on this or another card table, or a
    /// wormhole id to send the card to another project.
    public let columnId: Int
    /// 1-indexed position within the destination column. Defaults to 1 (top).
    public var position: Int32?

    public init(columnId: Int, position: Int32? = nil) {
        self.columnId = columnId
        self.position = position
    }
}
