// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson

public struct Event: Codable, Sendable {
    public let action: String
    public let createdAt: Date
    public let creator: Person
    public let id: Int
    public let recordingId: Int
    /// Present only on boostable events (action completed, adopted,
    /// column_changed or moved_in); the event boost operations refuse any
    /// other event with 403.
    public var boostsCount: Int32?
    /// Present only on boostable events; see boosts_count.
    public var boostsUrl: String?
    public var details: EventDetails?
    public var performedBy: Person?

    public init(
        action: String,
        createdAt: Date,
        creator: Person,
        id: Int,
        recordingId: Int,
        boostsCount: Int32? = nil,
        boostsUrl: String? = nil,
        details: EventDetails? = nil,
        performedBy: Person? = nil
    ) {
        self.action = action
        self.createdAt = createdAt
        self.creator = creator
        self.id = id
        self.recordingId = recordingId
        self.boostsCount = boostsCount
        self.boostsUrl = boostsUrl
        self.details = details
        self.performedBy = performedBy
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.action = try container.decode(String.self, forKey: "action")
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.creator = try container.decode(Person.self, forKey: "creator")
        self.id = try container.decode(Int.self, forKey: "id")
        self.recordingId = try container.decode(Int.self, forKey: "recordingId")
        self.boostsCount = try container.decodeIfPresent(Int32.self, forKey: "boostsCount")
        self.boostsUrl = try container.decodeIfPresent(String.self, forKey: "boostsUrl")
        self.details = try container.decodeIfPresent(EventDetails.self, forKey: "details")
        self.performedBy = try container.decodeIfPresent(Person.self, forKey: "performedBy")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.action, forKey: "action")
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.creator, forKey: "creator")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.recordingId, forKey: "recordingId")
        try container.encodeIfPresent(self.boostsCount, forKey: "boostsCount")
        try container.encodeIfPresent(self.boostsUrl, forKey: "boostsUrl")
        try container.encodeIfPresent(self.details, forKey: "details")
        try container.encodeIfPresent(self.performedBy, forKey: "performedBy")
    }
}
