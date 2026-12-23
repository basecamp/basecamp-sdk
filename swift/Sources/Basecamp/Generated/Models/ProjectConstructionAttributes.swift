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
    /// Who can join the new project: invite, employee or team. Basecamp stores this with the construction
    /// and applies it when the project is built, so a value outside the enum
    /// isn't refused up front: the construction fails.
    public var admissions: AdmissionsPolicy?
    public var description: String?
    /// Date the new project starts on. Template dates are relative to the start
    /// of the template's first week, and template weeks start on a Sunday, so
    /// the project's dates are anchored to the Sunday on or before this date.
    /// Omitted, they are anchored to the week in which the construction is
    /// processed.
    public var startDate: String?
    /// Turn on the new project's timesheet. Basecamp ignores this when the
    /// caller can't use timesheets (the account lacks them, or the caller is a
    /// client).
    public var timesheetEnabled: Bool?

    public init(
        name: String,
        admissions: AdmissionsPolicy? = nil,
        description: String? = nil,
        startDate: String? = nil,
        timesheetEnabled: Bool? = nil
    ) {
        self.name = name
        self.admissions = admissions
        self.description = description
        self.startDate = startDate
        self.timesheetEnabled = timesheetEnabled
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.name = try container.decode(String.self, forKey: "name")
        self.admissions = try container.decodeIfPresent(AdmissionsPolicy.self, forKey: "admissions")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.startDate = try container.decodeIfPresent(String.self, forKey: "startDate")
        self.timesheetEnabled = try container.decodeIfPresent(Bool.self, forKey: "timesheetEnabled")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.name, forKey: "name")
        try container.encodeIfPresent(self.admissions, forKey: "admissions")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
        try container.encodeIfPresent(self.timesheetEnabled, forKey: "timesheetEnabled")
    }
}
