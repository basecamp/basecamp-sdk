// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct UpdateDeviceRequest: Codable, Sendable {
    public var name: String?
    public var platform: DevicePlatform?
    public var token: String?
    public var uuid: String?

    public init(
        name: String? = nil,
        platform: DevicePlatform? = nil,
        token: String? = nil,
        uuid: String? = nil
    ) {
        self.name = name
        self.platform = platform
        self.token = token
        self.uuid = uuid
    }
}
