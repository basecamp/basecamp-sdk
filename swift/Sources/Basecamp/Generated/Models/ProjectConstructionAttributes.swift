// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ProjectConstructionAttributes: Codable, Sendable {
    public let name: String
    public var admissions: AdmissionsPolicy?
    public var description: String?
    public var startDate: String?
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
}
