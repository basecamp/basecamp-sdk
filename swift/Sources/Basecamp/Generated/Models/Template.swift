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

public struct Template: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public let name: String
    public let updatedAt: Date
    public var anchorKind: TemplateAnchorKind?
    public var appUrl: String?
    public var description: String?
    public var dock: [DockItem]?
    public var status: ProjectStatus?
    public var url: String?

    public init(
        createdAt: Date,
        id: Int,
        name: String,
        updatedAt: Date,
        anchorKind: TemplateAnchorKind? = nil,
        appUrl: String? = nil,
        description: String? = nil,
        dock: [DockItem]? = nil,
        status: ProjectStatus? = nil,
        url: String? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.name = name
        self.updatedAt = updatedAt
        self.anchorKind = anchorKind
        self.appUrl = appUrl
        self.description = description
        self.dock = dock
        self.status = status
        self.url = url
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.anchorKind = try container.decodeIfPresent(TemplateAnchorKind.self, forKey: "anchorKind")
        self.appUrl = try container.decodeIfPresent(String.self, forKey: "appUrl")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.dock = try container.decodeIfPresent([DockItem].self, forKey: "dock")
        self.status = try container.decodeIfPresent(ProjectStatus.self, forKey: "status")
        self.url = try container.decodeIfPresent(String.self, forKey: "url")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.anchorKind, forKey: "anchorKind")
        try container.encodeIfPresent(self.appUrl, forKey: "appUrl")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.dock, forKey: "dock")
        try container.encodeIfPresent(self.status, forKey: "status")
        try container.encodeIfPresent(self.url, forKey: "url")
    }
}
