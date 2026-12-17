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

public struct ProjectConstructionAttributes: Codable, Sendable {
    public let name: String
    public var admissions: AdmissionsPolicy?
    public var description: String?
    public var endDate: String?
    public var startDate: String?
    public var timesheetEnabled: Bool?

    public init(
        name: String,
        admissions: AdmissionsPolicy? = nil,
        description: String? = nil,
        endDate: String? = nil,
        startDate: String? = nil,
        timesheetEnabled: Bool? = nil
    ) {
        self.name = name
        self.admissions = admissions
        self.description = description
        self.endDate = endDate
        self.startDate = startDate
        self.timesheetEnabled = timesheetEnabled
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.name = try container.decode(String.self, forKey: "name")
        self.admissions = try container.decodeIfPresent(AdmissionsPolicy.self, forKey: "admissions")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.endDate = try container.decodeIfPresent(String.self, forKey: "endDate")
        self.startDate = try container.decodeIfPresent(String.self, forKey: "startDate")
        self.timesheetEnabled = try container.decodeIfPresent(Bool.self, forKey: "timesheetEnabled")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.name, forKey: "name")
        try container.encodeIfPresent(self.admissions, forKey: "admissions")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
        try container.encodeIfPresent(self.timesheetEnabled, forKey: "timesheetEnabled")
    }
}
