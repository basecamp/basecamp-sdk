// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

/// One thing that is unread for the current user.
public struct Unread: Codable, Sendable {
    /// Names what is unread, the same value as `Notification.readable_identifier`.
    public let identifier: String
    /// Its signed global id, the same value as `Notification.readable_sgid`. Pass
    /// it to MarkAsRead or MarkReadableRead.
    public let readable: String
    /// The part of the notifications menu it belongs to, as `Notification.section`.
    public let section: String

    public init(identifier: String, readable: String, section: String) {
        self.identifier = identifier
        self.readable = readable
        self.section = section
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.identifier = try container.decode(String.self, forKey: "identifier")
        self.readable = try container.decode(String.self, forKey: "readable")
        self.section = try container.decode(String.self, forKey: "section")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.identifier, forKey: "identifier")
        try container.encode(self.readable, forKey: "readable")
        try container.encode(self.section, forKey: "section")
    }
}
