// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct RecordingCompletion: Codable, Sendable {
    public let createdAt: Date
    public let creator: Person

    public init(createdAt: Date, creator: Person) {
        self.createdAt = createdAt
        self.creator = creator
    }

    enum CodingKeys: String, CodingKey {
        case createdAt
        case creator
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.createdAt = try container.decodeWireInstant(forKey: .createdAt)
        self.creator = try container.decode(Person.self, forKey: .creator)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeWireInstant(self.createdAt, forKey: .createdAt)
        try container.encode(self.creator, forKey: .creator)
    }
}
