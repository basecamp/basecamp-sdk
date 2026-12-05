// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent

public struct CreateEventBoostRequest: Codable, Sendable {
    public let content: String

    public init(content: String) {
        self.content = content
    }
}
