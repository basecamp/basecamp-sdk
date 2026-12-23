// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCard
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket

/// One project's slice of a filtered card listing: the parent project and the
/// matching cards (each carrying its steps).
public struct BucketCardsGroup: Codable, Sendable {
    public let bucket: RecordingBucket
    public let cards: [Card]

    public init(bucket: RecordingBucket, cards: [Card]) {
        self.bucket = bucket
        self.cards = cards
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bucket = try container.decode(RecordingBucket.self, forKey: "bucket")
        self.cards = try container.decode([Card].self, forKey: "cards")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.cards, forKey: "cards")
    }
}
