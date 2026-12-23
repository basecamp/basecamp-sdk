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

/// One project's slice of a filtered to-do listing: the parent project and the
/// matching to-dos (each carrying its steps).
public struct BucketTodosGroup: Codable, Sendable {
    public let bucket: RecordingBucket
    public let todos: [Todo]

    public init(bucket: RecordingBucket, todos: [Todo]) {
        self.bucket = bucket
        self.todos = todos
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bucket = try container.decode(RecordingBucket.self, forKey: "bucket")
        self.todos = try container.decode([Todo].self, forKey: "todos")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.todos, forKey: "todos")
    }
}
