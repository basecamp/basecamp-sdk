// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct AccountLimits: Codable, Sendable {
    /// Whether the plan can archive projects and put them in the trash. When
    /// false, ArchiveProject answers 403, and TrashProject deletes the project
    /// permanently.
    public var canArchiveAndTrashProjects: Bool?
    public var canCreateProjects: Bool?
    public var canCreateUsers: Bool?
    public var canPinProjects: Bool?
    public var canUploadFiles: Bool?

    public init(
        canArchiveAndTrashProjects: Bool? = nil,
        canCreateProjects: Bool? = nil,
        canCreateUsers: Bool? = nil,
        canPinProjects: Bool? = nil,
        canUploadFiles: Bool? = nil
    ) {
        self.canArchiveAndTrashProjects = canArchiveAndTrashProjects
        self.canCreateProjects = canCreateProjects
        self.canCreateUsers = canCreateUsers
        self.canPinProjects = canPinProjects
        self.canUploadFiles = canUploadFiles
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.canArchiveAndTrashProjects = try container.decodeIfPresent(Bool.self, forKey: "canArchiveAndTrashProjects")
        self.canCreateProjects = try container.decodeIfPresent(Bool.self, forKey: "canCreateProjects")
        self.canCreateUsers = try container.decodeIfPresent(Bool.self, forKey: "canCreateUsers")
        self.canPinProjects = try container.decodeIfPresent(Bool.self, forKey: "canPinProjects")
        self.canUploadFiles = try container.decodeIfPresent(Bool.self, forKey: "canUploadFiles")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.canArchiveAndTrashProjects, forKey: "canArchiveAndTrashProjects")
        try container.encodeIfPresent(self.canCreateProjects, forKey: "canCreateProjects")
        try container.encodeIfPresent(self.canCreateUsers, forKey: "canCreateUsers")
        try container.encodeIfPresent(self.canPinProjects, forKey: "canPinProjects")
        try container.encodeIfPresent(self.canUploadFiles, forKey: "canUploadFiles")
    }
}
