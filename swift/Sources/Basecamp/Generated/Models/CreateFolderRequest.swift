// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedProject

public struct CreateFolderRequest: Codable, Sendable {
    /// The folder's name. Defaults to `New folder` when blank, null, or omitted.
    public var name: String?
    /// IDs of the projects to file into the folder — the same ids the folder
    /// reports back as `bucket_ids` and expands as `projects`. This does not
    /// round-trip under its own name. Omit it, or send null or an empty array,
    /// for an empty folder.
    public var projectIds: [Int]?

    public init(name: String? = nil, projectIds: [Int]? = nil) {
        self.name = name
        self.projectIds = projectIds
    }
}
