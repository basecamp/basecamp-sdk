// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct CardColumnOnHold: Codable, Sendable {
    public let cardsCount: Int32
    public let cardsUrl: String
    public let createdAt: Timestamp
    public let id: Int
    public let inheritsStatus: Bool
    public let status: RecordingStatus
    public let title: String
    public let updatedAt: Timestamp

    public init(
        cardsCount: Int32,
        cardsUrl: String,
        createdAt: Timestamp,
        id: Int,
        inheritsStatus: Bool,
        status: RecordingStatus,
        title: String,
        updatedAt: Timestamp
    ) {
        self.cardsCount = cardsCount
        self.cardsUrl = cardsUrl
        self.createdAt = createdAt
        self.id = id
        self.inheritsStatus = inheritsStatus
        self.status = status
        self.title = title
        self.updatedAt = updatedAt
    }
}
