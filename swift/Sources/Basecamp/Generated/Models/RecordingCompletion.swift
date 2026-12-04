// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct RecordingCompletion: Codable, Sendable {
    public let createdAt: Timestamp
    public let creator: Person

    public init(createdAt: Timestamp, creator: Person) {
        self.createdAt = createdAt
        self.creator = creator
    }
}
