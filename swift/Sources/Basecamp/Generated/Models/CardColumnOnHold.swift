// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct CardColumnOnHold: Codable, Sendable {
    public let cardsCount: Int32
    public let cardsUrl: String
    public let createdAt: Date
    public let id: Int
    public let inheritsStatus: Bool
    public let status: RecordingStatus
    public let title: String
    public let updatedAt: Date

    public init(
        cardsCount: Int32,
        cardsUrl: String,
        createdAt: Date,
        id: Int,
        inheritsStatus: Bool,
        status: RecordingStatus,
        title: String,
        updatedAt: Date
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

    enum CodingKeys: String, CodingKey {
        case cardsCount
        case cardsUrl
        case createdAt
        case id
        case inheritsStatus
        case status
        case title
        case updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.cardsCount = try container.decode(Int32.self, forKey: .cardsCount)
        self.cardsUrl = try container.decode(String.self, forKey: .cardsUrl)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.id = try container.decode(Int.self, forKey: .id)
        self.inheritsStatus = try container.decode(Bool.self, forKey: .inheritsStatus)
        self.status = try container.decode(RecordingStatus.self, forKey: .status)
        self.title = try container.decode(String.self, forKey: .title)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(self.cardsCount, forKey: .cardsCount)
        try container.encode(self.cardsUrl, forKey: .cardsUrl)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.inheritsStatus, forKey: .inheritsStatus)
        try container.encode(self.status, forKey: .status)
        try container.encode(self.title, forKey: .title)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
    }
}
