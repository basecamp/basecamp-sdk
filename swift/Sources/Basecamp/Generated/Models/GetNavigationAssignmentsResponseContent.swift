// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore
import BasecampMyAssignments
import BasecampPings

public struct GetNavigationAssignmentsResponseContent: Codable, Sendable {
    public let nonPriorities: [MyAssignment]
    public let priorities: [MyAssignment]

    public init(nonPriorities: [MyAssignment], priorities: [MyAssignment]) {
        self.nonPriorities = nonPriorities
        self.priorities = priorities
    }
}
