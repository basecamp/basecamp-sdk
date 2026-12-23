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

public struct SetCardStepCompletionRequest: Codable, Sendable {
    /// Set to "on" to complete the step, "" (empty) to uncomplete
    public let completion: String

    public init(completion: String) {
        self.completion = completion
    }
}
