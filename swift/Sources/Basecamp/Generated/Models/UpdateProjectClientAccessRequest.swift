// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct UpdateProjectClientAccessRequest: Codable, Sendable {
    /// New clients to invite by email.
    public var create: [CreateClientRequest]?
    /// Existing client people IDs to add to the project.
    public var grant: [Int]?
    /// Client people IDs to remove from the project.
    public var revoke: [Int]?

    public init(create: [CreateClientRequest]? = nil, grant: [Int]? = nil, revoke: [Int]? = nil) {
        self.create = create
        self.grant = grant
        self.revoke = revoke
    }
}
