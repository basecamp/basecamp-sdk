// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedSubtask
import BasecampSharedTodoBucket

public struct SetCardStepCompletionRequest: Codable, Sendable {
    public let completion: String

    public init(completion: String) {
        self.completion = completion
    }
}
