// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct UpdateVaultRequest: Codable, Sendable {
    public var title: String?

    public init(title: String? = nil) {
        self.title = title
    }
}
