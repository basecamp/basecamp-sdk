// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct CreateDeviceRequest: Codable, Sendable {
    /// The device's name as the person would recognize it ("Annie's iPhone").
    public let name: String
    /// Which push service `token` belongs to.
    public let platform: DevicePlatform
    /// The push token APNs or FCM issued for this install.
    public let token: String
    /// A stable identifier the app keeps for this install; the upsert key.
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

extension CreateDeviceRequest: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Every redacted member as [REDACTED] (SPEC.md §9).
    public var customMirror: Mirror {
        Mirror(self, children: [
            "name": name as Any,
            "platform": platform as Any,
            "token": SensitiveRendering.child(token),
            "uuid": uuid as Any,
        ], displayStyle: .struct)
    }

    public var description: String { SensitiveRendering.describe("CreateDeviceRequest", customMirror) }

    public var debugDescription: String { description }
}
