// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct Bookmark: Codable, Sendable {
    public let createdAt: Timestamp
    public let id: Int
    public let recording: Recording
    public let updatedAt: Timestamp

    public init(
        createdAt: Timestamp,
        id: Int,
        recording: Recording,
        updatedAt: Timestamp
    ) {
        self.createdAt = createdAt
        self.id = id
        self.recording = recording
        self.updatedAt = updatedAt
    }
}
