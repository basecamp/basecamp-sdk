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

public struct TemplateLibraryCardTables: Codable, Sendable {
    public let bucket: RecordingBucket
    /// Active templates in title order, as recording projections: read one through
    /// GetCardTable to see its columns.
    public let cardTables: [Recording]
    public let kanbanBoardset: RecordingParent?

    public init(bucket: RecordingBucket, cardTables: [Recording], kanbanBoardset: RecordingParent?) {
        self.bucket = bucket
        self.cardTables = cardTables
        self.kanbanBoardset = kanbanBoardset
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.bucket = try container.decode(RecordingBucket.self, forKey: "bucket")
        self.cardTables = try container.decode([Recording].self, forKey: "cardTables")
        self.kanbanBoardset = try container.decode(RecordingParent?.self, forKey: "kanbanBoardset")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.bucket, forKey: "bucket")
        try container.encode(self.cardTables, forKey: "cardTables")
        try container.encode(self.kanbanBoardset, forKey: "kanbanBoardset")
    }
}
