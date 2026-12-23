// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

/// The project's client-enablement state after a toggle.
public struct ProjectClientEnablement: Codable, Sendable {
    public let clientsEnabled: Bool

    public init(clientsEnabled: Bool) {
        self.clientsEnabled = clientsEnabled
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.clientsEnabled = try container.decode(Bool.self, forKey: "clientsEnabled")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.clientsEnabled, forKey: "clientsEnabled")
    }
}
