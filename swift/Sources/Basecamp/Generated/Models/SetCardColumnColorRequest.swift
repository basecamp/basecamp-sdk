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

public struct SetCardColumnColorRequest: Codable, Sendable {
    /// Valid colors: white, red, orange, yellow, green, blue, aqua, purple, gray, pink, brown
    public let color: String

    public init(color: String) {
        self.color = color
    }
}
