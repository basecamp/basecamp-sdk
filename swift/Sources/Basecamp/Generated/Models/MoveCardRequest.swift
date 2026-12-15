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
    public let columnId: Int
    public var position: Int32?

    public init(columnId: Int, position: Int32? = nil) {
        self.columnId = columnId
        self.position = position
    }
}
