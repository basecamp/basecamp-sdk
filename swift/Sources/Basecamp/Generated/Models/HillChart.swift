// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct HillChart: Codable, Sendable {
    public let enabled: Bool
    public let stale: Bool
    public var appUpdateUrl: String?
    public var appVersionsUrl: String?
    public var dots: [HillChartDot]?
    public var updatedAt: Date?
    /// API URL of the chart's progress updates (`ListHillChartVersions`).
    /// Present only when the chart has at least one progress update.
    public var versionsUrl: String?

    public init(
        enabled: Bool,
        stale: Bool,
        appUpdateUrl: String? = nil,
        appVersionsUrl: String? = nil,
        dots: [HillChartDot]? = nil,
        updatedAt: Date? = nil,
        versionsUrl: String? = nil
    ) {
        self.enabled = enabled
        self.stale = stale
        self.appUpdateUrl = appUpdateUrl
        self.appVersionsUrl = appVersionsUrl
        self.dots = dots
        self.updatedAt = updatedAt
        self.versionsUrl = versionsUrl
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.enabled = try container.decode(Bool.self, forKey: "enabled")
        self.stale = try container.decode(Bool.self, forKey: "stale")
        self.appUpdateUrl = try container.decodeIfPresent(String.self, forKey: "appUpdateUrl")
        self.appVersionsUrl = try container.decodeIfPresent(String.self, forKey: "appVersionsUrl")
        self.dots = try container.decodeIfPresent([HillChartDot].self, forKey: "dots")
        self.updatedAt = try container.decodeWireInstantIfPresent(forKey: "updatedAt")
        self.versionsUrl = try container.decodeIfPresent(String.self, forKey: "versionsUrl")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.enabled, forKey: "enabled")
        try container.encode(self.stale, forKey: "stale")
        try container.encodeIfPresent(self.appUpdateUrl, forKey: "appUpdateUrl")
        try container.encodeIfPresent(self.appVersionsUrl, forKey: "appVersionsUrl")
        try container.encodeIfPresent(self.dots, forKey: "dots")
        try container.encodeWireInstantIfPresent(self.updatedAt, forKey: "updatedAt")
        try container.encodeIfPresent(self.versionsUrl, forKey: "versionsUrl")
    }
}
