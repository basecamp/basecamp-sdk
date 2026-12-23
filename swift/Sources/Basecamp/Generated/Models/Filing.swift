// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// A move or copy of a recording into another project, as MoveRecording,
/// CopyRecording and GetFiling answer it.
public struct Filing: Codable, Sendable {
    public let id: Int
    public let sourceRecordingId: Int
    public let status: FilingStatus
    /// Move|Copy
    public let type: String
    /// The filing's own API URL, for polling.
    public let url: String
    public var destinationRecording: FilingDestinationRecording?

    public init(
        id: Int,
        sourceRecordingId: Int,
        status: FilingStatus,
        type: String,
        url: String,
        destinationRecording: FilingDestinationRecording? = nil
    ) {
        self.id = id
        self.sourceRecordingId = sourceRecordingId
        self.status = status
        self.type = type
        self.url = url
        self.destinationRecording = destinationRecording
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.sourceRecordingId = try container.decode(Int.self, forKey: "sourceRecordingId")
        self.status = try container.decode(FilingStatus.self, forKey: "status")
        self.type = try container.decode(String.self, forKey: "type")
        self.url = try container.decode(String.self, forKey: "url")
        self.destinationRecording = try container.decodeIfPresent(FilingDestinationRecording.self, forKey: "destinationRecording")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.sourceRecordingId, forKey: "sourceRecordingId")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.type, forKey: "type")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.destinationRecording, forKey: "destinationRecording")
    }
}
