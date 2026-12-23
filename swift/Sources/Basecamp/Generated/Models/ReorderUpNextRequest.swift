// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct ReorderUpNextRequest: Codable, Sendable {
    /// The 1-based position to move it to.
    public let position: Int32
    /// The recording id to move, chosen the same way as when prioritizing.
    public let sourceId: Int

    public init(position: Int32, sourceId: Int) {
        self.position = position
        self.sourceId = sourceId
    }
}
