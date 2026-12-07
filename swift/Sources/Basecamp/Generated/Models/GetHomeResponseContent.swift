// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampFolders
import BasecampSharedAdmissionsPolicy
import BasecampSharedProject

public struct GetHomeResponseContent: Codable, Sendable {
    public let orderedRootBucketIds: [Int]
    public let projects: [Project]
    public let stacks: [Folder]

    public init(orderedRootBucketIds: [Int], projects: [Project], stacks: [Folder]) {
        self.orderedRootBucketIds = orderedRootBucketIds
        self.projects = projects
        self.stacks = stacks
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.orderedRootBucketIds = try container.decode([Int].self, forKey: "orderedRootBucketIds")
        self.projects = try container.decode([Project].self, forKey: "projects")
        self.stacks = try container.decode([Folder].self, forKey: "stacks")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.orderedRootBucketIds, forKey: "orderedRootBucketIds")
        try container.encode(self.projects, forKey: "projects")
        try container.encode(self.stacks, forKey: "stacks")
    }
}
