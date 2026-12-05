// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct Bookmark: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public let recording: Recording
    public let updatedAt: Date

    public init(
        createdAt: Date,
        id: Int,
        recording: Recording,
        updatedAt: Date
    ) {
        self.createdAt = createdAt
        self.id = id
        self.recording = recording
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey {
        case createdAt
        case id
        case recording
        case updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.id = try container.decode(Int.self, forKey: .id)
        self.recording = try container.decode(Recording.self, forKey: .recording)
        self.updatedAt = try container.decodeWireInstant(forKey: .updatedAt)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.id, forKey: .id)
        try container.encode(self.recording, forKey: .recording)
        try container.encodeWireInstant(self.updatedAt, forKey: .updatedAt)
    }
}
