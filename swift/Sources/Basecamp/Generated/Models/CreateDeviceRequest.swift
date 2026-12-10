// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct CreateDeviceRequest: Codable, Sendable {
    public let name: String
    public let platform: DevicePlatform
    public let token: String
    public let uuid: String

    public init(
        name: String,
        platform: DevicePlatform,
        token: String,
        uuid: String
    ) {
        self.name = name
        self.platform = platform
        self.token = token
        self.uuid = uuid
    }
}
