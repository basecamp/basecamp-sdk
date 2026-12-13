// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingType

public struct Boost: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public var booster: Person?
    public var content: String?
    public var recording: RecordingParent?

    public init(
        createdAt: Date,
        id: Int,
        booster: Person? = nil,
        content: String? = nil,
        recording: RecordingParent? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.booster = booster
        self.content = content
        self.recording = recording
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.booster = try container.decodeIfPresent(Person.self, forKey: "booster")
        self.content = try container.decodeIfPresent(String.self, forKey: "content")
        self.recording = try container.decodeIfPresent(RecordingParent.self, forKey: "recording")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encodeIfPresent(self.booster, forKey: "booster")
        try container.encodeIfPresent(self.content, forKey: "content")
        try container.encodeIfPresent(self.recording, forKey: "recording")
    }
}
