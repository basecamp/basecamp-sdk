// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore
import BasecampFolders

public struct GetHomeResponseContent: Codable, Sendable {
    public let orderedRootBucketIds: [Int]
    public let projects: [Project]
    public let stacks: [Folder]

    public init(orderedRootBucketIds: [Int], projects: [Project], stacks: [Folder]) {
        self.orderedRootBucketIds = orderedRootBucketIds
        self.projects = projects
        self.stacks = stacks
    }
}
