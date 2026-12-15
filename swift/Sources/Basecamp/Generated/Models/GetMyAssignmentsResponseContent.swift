// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct GetMyAssignmentsResponseContent: Codable, Sendable {
    public var nonPriorities: [MyAssignment]?
    public var priorities: [MyAssignment]?

    public init(nonPriorities: [MyAssignment]? = nil, priorities: [MyAssignment]? = nil) {
        self.nonPriorities = nonPriorities
        self.priorities = priorities
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.nonPriorities = try container.decodeIfPresent([MyAssignment].self, forKey: "nonPriorities")
        self.priorities = try container.decodeIfPresent([MyAssignment].self, forKey: "priorities")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.nonPriorities, forKey: "nonPriorities")
        try container.encodeIfPresent(self.priorities, forKey: "priorities")
    }
}
