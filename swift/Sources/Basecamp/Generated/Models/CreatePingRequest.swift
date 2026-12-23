// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct CreatePingRequest: Codable, Sendable {
    /// Create a new group even when a Ping with exactly these people exists.
    public var newGroup: Bool?
    /// Person ids of the people to ping. People the caller cannot reach are
    /// dropped.
    public let userIds: [Int]

    public init(newGroup: Bool? = nil, userIds: [Int]) {
        self.newGroup = newGroup
        self.userIds = userIds
    }
}
