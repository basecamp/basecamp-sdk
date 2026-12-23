// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct PrioritizeAssignmentRequest: Codable, Sendable {
    /// The recording id to prioritize.
    public let id: Int

    public init(id: Int) {
        self.id = id
    }
}
