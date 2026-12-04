// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct UpcomingAssignableCompletion: Codable, Sendable {
    public let createdAt: Timestamp
    public let creator: UpcomingSchedulePerson

    public init(createdAt: Timestamp, creator: UpcomingSchedulePerson) {
        self.createdAt = createdAt
        self.creator = creator
    }
}
