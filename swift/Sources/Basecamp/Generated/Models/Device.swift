// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

/// A device registered for push notifications: every column of bc3's
/// `devices` row, as `render json: @device` serializes it.
public struct Device: Codable, Sendable {
    public let createdAt: Date
    public let id: Int
    public let name: String
    /// The push token for `platform`'s service.
    public let token: String
    public let updatedAt: Date
    /// bc3's id for the user (the person in this account) the device belongs
    /// to. Not a person id: no other operation takes or answers it.
    public let userId: Int
    /// Which push service `token` belongs to. Null on a row registered before
    /// bc3 required it.
    public var platform: DevicePlatform?
    /// The install's stable identifier. Null on a row registered before bc3
    /// keyed devices on it.
    public var uuid: String?

    public init(
        createdAt: Date,
        id: Int,
        name: String,
        token: String,
        updatedAt: Date,
        userId: Int,
        platform: DevicePlatform? = nil,
        uuid: String? = nil
    ) {
        self.createdAt = createdAt
        self.id = id
        self.name = name
        self.token = token
        self.updatedAt = updatedAt
        self.userId = userId
        self.platform = platform
        self.uuid = uuid
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.createdAt = try container.decodeWireInstant(forKey: "createdAt")
        self.id = try container.decode(Int.self, forKey: "id")
        self.name = try container.decode(String.self, forKey: "name")
        self.token = try container.decode(String.self, forKey: "token")
        self.updatedAt = try container.decodeWireInstant(forKey: "updatedAt")
        self.userId = try container.decode(Int.self, forKey: "userId")
        self.platform = try container.decodeIfPresent(DevicePlatform.self, forKey: "platform")
        self.uuid = try container.decodeIfPresent(String.self, forKey: "uuid")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeWireInstant(self.createdAt, forKey: "createdAt")
        try container.encode(self.id, forKey: "id")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.token, forKey: "token")
        try container.encodeWireInstant(self.updatedAt, forKey: "updatedAt")
        try container.encode(self.userId, forKey: "userId")
        try container.encodeIfPresent(self.platform, forKey: "platform")
        try container.encodeIfPresent(self.uuid, forKey: "uuid")
    }
}

extension Device: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Every redacted member as [REDACTED] (SPEC.md §9).
    public var customMirror: Mirror {
        Mirror(self, children: [
            "createdAt": createdAt as Any,
            "id": id as Any,
            "name": name as Any,
            "token": SensitiveRendering.child(token),
            "updatedAt": updatedAt as Any,
            "userId": userId as Any,
            "platform": platform as Any,
            "uuid": uuid as Any,
        ], displayStyle: .struct)
    }

    public var description: String { SensitiveRendering.describe("Device", customMirror) }

    public var debugDescription: String { description }
}
