// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct UpdateCampfireLineRequest: Codable, Sendable {
    /// The new line content, interpreted as rich text (HTML)
    public let content: String

    public init(content: String) {
        self.content = content
    }
}
