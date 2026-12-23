// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

public struct UpdateDoorRequest: Codable, Sendable {
    public var door: UpdateDoorPayload?
    /// Whether the project's clients can see the external link. Omitted keeps
    /// the current visibility.
    public var visibleToClients: Bool?

    public init(door: UpdateDoorPayload? = nil, visibleToClients: Bool? = nil) {
        self.door = door
        self.visibleToClients = visibleToClients
    }
}
