// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct OutOfOfficePayload: Codable, Sendable {
    public let endDate: String
    public let startDate: String

    public init(endDate: String, startDate: String) {
        self.endDate = endDate
        self.startDate = startDate
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.endDate = try container.decode(String.self, forKey: "endDate")
        self.startDate = try container.decode(String.self, forKey: "startDate")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.endDate, forKey: "endDate")
        try container.encode(self.startDate, forKey: "startDate")
    }
}
