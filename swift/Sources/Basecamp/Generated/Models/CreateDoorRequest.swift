// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

public struct CreateDoorRequest: Codable, Sendable {
    public let door: CreateDoorPayload
    public var visibleToClients: Bool?

    public init(door: CreateDoorPayload, visibleToClients: Bool? = nil) {
        self.door = door
        self.visibleToClients = visibleToClients
    }
}
