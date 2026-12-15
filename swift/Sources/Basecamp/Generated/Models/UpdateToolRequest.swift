// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType

public struct UpdateToolRequest: Codable, Sendable {
    public let title: String

    public init(title: String) {
        self.title = title
    }
}
