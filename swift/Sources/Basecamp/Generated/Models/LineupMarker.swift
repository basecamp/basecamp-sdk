// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct LineupMarker: Codable, Sendable {
    public let createdAt: Timestamp
    public let date: CalendarDate
    public let id: Int
    public let name: String
    public let updatedAt: Timestamp

    public init(
        createdAt: Timestamp,
        date: CalendarDate,
        id: Int,
        name: String,
        updatedAt: Timestamp
    ) {
        self.createdAt = createdAt
        self.date = date
        self.id = id
        self.name = name
        self.updatedAt = updatedAt
    }
}
