// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingType

public struct MyAssignmentProjectList: Codable, Sendable {
    public let appUrl: String
    public let assignments: [MyAssignment]
    public let id: Int
    public let title: String
    public let type: RecordingType

    public init(
        appUrl: String,
        assignments: [MyAssignment],
        id: Int,
        title: String,
        type: RecordingType
    ) {
        self.appUrl = appUrl
        self.assignments = assignments
        self.id = id
        self.title = title
        self.type = type
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appUrl = try container.decode(String.self, forKey: "appUrl")
        self.assignments = try container.decode([MyAssignment].self, forKey: "assignments")
        self.id = try container.decode(Int.self, forKey: "id")
        self.title = try container.decode(String.self, forKey: "title")
        self.type = try container.decode(RecordingType.self, forKey: "type")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appUrl, forKey: "appUrl")
        try container.encode(self.assignments, forKey: "assignments")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.title, forKey: "title")
        try container.encode(self.type, forKey: "type")
    }
}
