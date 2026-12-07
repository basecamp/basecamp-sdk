// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus

public struct RepositionToolRequest: Codable, Sendable {
    public let position: Int32

    public init(position: Int32) {
        self.position = position
    }
}
