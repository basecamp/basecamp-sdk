// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct UpdateScheduleSettingsRequest: Codable, Sendable {
    public let includeDueAssignments: Bool

    public init(includeDueAssignments: Bool) {
        self.includeDueAssignments = includeDueAssignments
    }
}
