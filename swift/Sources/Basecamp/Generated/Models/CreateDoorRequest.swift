// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

public struct CreateDoorRequest: Codable, Sendable {
    public let door: CreateDoorPayload
    /// Whether the project's clients can see the external link. Omitted means
    /// false: the link is private to the team. A client caller always creates a
    /// client-visible link regardless of what is sent.
    public var visibleToClients: Bool?

    public init(door: CreateDoorPayload, visibleToClients: Bool? = nil) {
        self.door = door
        self.visibleToClients = visibleToClients
    }
}
