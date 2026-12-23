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

/// The current user's bookmark state for one recording.
public struct BookmarkStatus: Codable, Sendable {
    public let bookmarked: Bool

    public init(bookmarked: Bool) {
        self.bookmarked = bookmarked
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bookmarked = try container.decode(Bool.self, forKey: "bookmarked")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bookmarked, forKey: "bookmarked")
    }
}
