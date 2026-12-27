// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedCardColumnOnHold
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct SearchMetadata: Codable, Sendable {
    public let defaultBucketLabel: String
    public let defaultCircleLabel: String
    public let defaultCreatorLabel: String
    public let defaultFileTypeLabel: String
    public let defaultTypeLabel: String
    public let fileSearchTypes: [SearchType]
    public let recordingSearchTypes: [SearchType]

    public init(
        defaultBucketLabel: String,
        defaultCircleLabel: String,
        defaultCreatorLabel: String,
        defaultFileTypeLabel: String,
        defaultTypeLabel: String,
        fileSearchTypes: [SearchType],
        recordingSearchTypes: [SearchType]
    ) {
        self.defaultBucketLabel = defaultBucketLabel
        self.defaultCircleLabel = defaultCircleLabel
        self.defaultCreatorLabel = defaultCreatorLabel
        self.defaultFileTypeLabel = defaultFileTypeLabel
        self.defaultTypeLabel = defaultTypeLabel
        self.fileSearchTypes = fileSearchTypes
        self.recordingSearchTypes = recordingSearchTypes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.defaultBucketLabel = try container.decode(String.self, forKey: "defaultBucketLabel")
        self.defaultCircleLabel = try container.decode(String.self, forKey: "defaultCircleLabel")
        self.defaultCreatorLabel = try container.decode(String.self, forKey: "defaultCreatorLabel")
        self.defaultFileTypeLabel = try container.decode(String.self, forKey: "defaultFileTypeLabel")
        self.defaultTypeLabel = try container.decode(String.self, forKey: "defaultTypeLabel")
        self.fileSearchTypes = try container.decode([SearchType].self, forKey: "fileSearchTypes")
        self.recordingSearchTypes = try container.decode([SearchType].self, forKey: "recordingSearchTypes")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.defaultBucketLabel, forKey: "defaultBucketLabel")
        try container.encode(self.defaultCircleLabel, forKey: "defaultCircleLabel")
        try container.encode(self.defaultCreatorLabel, forKey: "defaultCreatorLabel")
        try container.encode(self.defaultFileTypeLabel, forKey: "defaultFileTypeLabel")
        try container.encode(self.defaultTypeLabel, forKey: "defaultTypeLabel")
        try container.encode(self.fileSearchTypes, forKey: "fileSearchTypes")
        try container.encode(self.recordingSearchTypes, forKey: "recordingSearchTypes")
    }
}
