// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampFolders
import BasecampSharedAdmissionsPolicy
import BasecampSharedProject

public struct ScheduleAttributes: Codable, Sendable {
    public var endDate: String?
    public var startDate: String?

    public init(endDate: String? = nil, startDate: String? = nil) {
        self.endDate = endDate
        self.startDate = startDate
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.endDate = try container.decodeIfPresent(String.self, forKey: "endDate")
        self.startDate = try container.decodeIfPresent(String.self, forKey: "startDate")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
    }
}
