// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct GetNavigationAssignmentsResponseContent: Codable, Sendable {
    public let nonPriorities: [MyAssignment]
    public let priorities: [MyAssignment]

    public init(nonPriorities: [MyAssignment], priorities: [MyAssignment]) {
        self.nonPriorities = nonPriorities
        self.priorities = priorities
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.nonPriorities = try container.decode([MyAssignment].self, forKey: "nonPriorities")
        self.priorities = try container.decode([MyAssignment].self, forKey: "priorities")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.nonPriorities, forKey: "nonPriorities")
        try container.encode(self.priorities, forKey: "priorities")
    }
}
