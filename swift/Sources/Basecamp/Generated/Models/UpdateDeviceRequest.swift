// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct UpdateDeviceRequest: Codable, Sendable {
    /// The device's name as the person would recognize it.
    public var name: String?
    /// Which push service `token` belongs to.
    public var platform: DevicePlatform?
    /// The push token APNs or FCM issued for this install.
    public var token: String?
    /// The install's stable identifier, the key CreateDevice upserts on.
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

extension UpdateDeviceRequest: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Every redacted member as [REDACTED] (SPEC.md §9).
    public var customMirror: Mirror {
        Mirror(self, children: [
            "name": name as Any,
            "platform": platform as Any,
            "token": SensitiveRendering.child(token),
            "uuid": uuid as Any,
        ], displayStyle: .struct)
    }

    public var description: String { SensitiveRendering.describe("UpdateDeviceRequest", customMirror) }

    public var debugDescription: String { description }
}
