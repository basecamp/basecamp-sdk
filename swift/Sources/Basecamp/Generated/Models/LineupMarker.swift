// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct LineupMarker: Codable, Sendable {
    public let createdAt: Date
    public let date: CalendarDate
    public let id: Int
    public let name: String
    public let updatedAt: Date

    public init(
        createdAt: Date,
        date: CalendarDate,
        id: Int,
        name: String,
        updatedAt: Date
    ) {
        self.createdAt = createdAt
        self.date = date
        self.id = id
        self.name = name
        self.updatedAt = updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.date = try container.decode(CalendarDate.self, forKey: "date")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.date, forKey: "date")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
    }
}
