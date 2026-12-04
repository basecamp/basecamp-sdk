// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct MessageType: Codable, Sendable {
    public let createdAt: Timestamp
    public let icon: String
    public let id: Int
    public let name: String
    public let updatedAt: Timestamp

    public init(
        createdAt: Timestamp,
        icon: String,
        id: Int,
        name: String,
        updatedAt: Timestamp
    ) {
        self.createdAt = createdAt
        self.icon = icon
        self.id = id
        self.name = name
        self.updatedAt = updatedAt
    }
}
