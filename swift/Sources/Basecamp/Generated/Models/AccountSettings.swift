// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct AccountSettings: Codable, Sendable {
    public var companyHqEnabled: Bool?
    public var projectsEnabled: Bool?
    public var teamsEnabled: Bool?

    public init(companyHqEnabled: Bool? = nil, projectsEnabled: Bool? = nil, teamsEnabled: Bool? = nil) {
        self.companyHqEnabled = companyHqEnabled
        self.projectsEnabled = projectsEnabled
        self.teamsEnabled = teamsEnabled
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.companyHqEnabled = try container.decodeIfPresent(Bool.self, forKey: "companyHqEnabled")
        self.projectsEnabled = try container.decodeIfPresent(Bool.self, forKey: "projectsEnabled")
        self.teamsEnabled = try container.decodeIfPresent(Bool.self, forKey: "teamsEnabled")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.companyHqEnabled, forKey: "companyHqEnabled")
        try container.encodeIfPresent(self.projectsEnabled, forKey: "projectsEnabled")
        try container.encodeIfPresent(self.teamsEnabled, forKey: "teamsEnabled")
    }
}
