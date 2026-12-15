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

public struct TemplateLibraryCopy: Codable, Sendable {
    public let destinationParentId: Int
    public let id: Int
    public let sourceRecordingId: Int
    public let status: FilingStatus
    public let url: String
    public var destinationCardTable: CardTable?
    public var destinationTodolist: Todolist?

    public init(
        destinationParentId: Int,
        id: Int,
        sourceRecordingId: Int,
        status: FilingStatus,
        url: String,
        destinationCardTable: CardTable? = nil,
        destinationTodolist: Todolist? = nil
    ) {
        self.destinationParentId = destinationParentId
        self.id = id
        self.sourceRecordingId = sourceRecordingId
        self.status = status
        self.url = url
        self.destinationCardTable = destinationCardTable
        self.destinationTodolist = destinationTodolist
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.destinationParentId = try container.decode(Int.self, forKey: "destinationParentId")
        self.id = try container.decode(Int.self, forKey: "id")
        self.sourceRecordingId = try container.decode(Int.self, forKey: "sourceRecordingId")
        self.status = try container.decode(FilingStatus.self, forKey: "status")
        self.url = try container.decode(String.self, forKey: "url")
        self.destinationCardTable = try container.decodeIfPresent(CardTable.self, forKey: "destinationCardTable")
        self.destinationTodolist = try container.decodeIfPresent(Todolist.self, forKey: "destinationTodolist")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.destinationParentId, forKey: "destinationParentId")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.sourceRecordingId, forKey: "sourceRecordingId")
        try container.encode(self.status, forKey: "status")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.destinationCardTable, forKey: "destinationCardTable")
        try container.encodeIfPresent(self.destinationTodolist, forKey: "destinationTodolist")
    }
}
