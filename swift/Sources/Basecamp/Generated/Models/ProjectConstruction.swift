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

public struct ProjectConstruction: Codable, Sendable {
    public let id: Int
    public let status: ProjectConstructionStatus
    public var project: Project?
    public var url: String?

    public init(
        id: Int,
        status: ProjectConstructionStatus,
        project: Project? = nil,
        url: String? = nil
    ) {
        self.id = id
        self.status = status
        self.project = project
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.status = try container.decode(ProjectConstructionStatus.self, forKey: "status")
        self.project = try container.decodeIfPresent(Project.self, forKey: "project")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.status, forKey: "status")
        try container.encodeIfPresent(self.project, forKey: "project")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
