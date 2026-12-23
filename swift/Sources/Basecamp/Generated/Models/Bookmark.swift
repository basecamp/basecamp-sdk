// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// A personal bookmark: the current user's link to a single recording.
/// The wrapped recording is the shared recording projection, whose `parent`
/// is optional (docked recordings and doors omit it).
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

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.recording = try container.decode(Recording.self, forKey: "recording")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.recording, forKey: "recording")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
    }
}
