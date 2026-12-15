// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedAdmissionsPolicy
import BasecampSharedCardColumn
import BasecampSharedCardColumnOnHold
import BasecampSharedCardTable
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedProject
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
import BasecampSharedTodolist
import BasecampSharedWormhole

public struct TemplateLibraryTodolists: Codable, Sendable {
    public let bucket: RecordingBucket
    public let todolists: [Todolist]
    public let todoset: RecordingParent

    public init(bucket: RecordingBucket, todolists: [Todolist], todoset: RecordingParent) {
        self.bucket = bucket
        self.todolists = todolists
        self.todoset = todoset
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bucket = try container.decode(RecordingBucket.self, forKey: "bucket")
        self.todolists = try container.decode([Todolist].self, forKey: "todolists")
        self.todoset = try container.decode(RecordingParent.self, forKey: "todoset")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.todolists, forKey: "todolists")
        try container.encode(self.todoset, forKey: "todoset")
    }
}
