// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ProjectConstruction: Codable, Sendable {
    public let id: Int
    public let status: ProjectConstructionStatus
    public var project: Project?
    public var url: String?

    public init(
        id: Int,
        status: ProjectConstructionStatus,
        project: Project? = nil,
        url: String? = nil
    ) {
        self.id = id
        self.status = status
        self.project = project
        self.url = url
    }
}
