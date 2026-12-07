// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingParent
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct TimelineEventData: Codable, Sendable {
    public let allDay: Bool
    public let endsAt: FlexibleTime?
    public let startsAt: FlexibleTime?

    public init(allDay: Bool, endsAt: FlexibleTime?, startsAt: FlexibleTime?) {
        self.allDay = allDay
        self.endsAt = endsAt
        self.startsAt = startsAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.allDay = try container.decode(Bool.self, forKey: "allDay")
        self.endsAt = try container.decode(FlexibleTime?.self, forKey: "endsAt")
        self.startsAt = try container.decode(FlexibleTime?.self, forKey: "startsAt")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.allDay, forKey: "allDay")
        try container.encode(self.endsAt, forKey: "endsAt")
        try container.encode(self.startsAt, forKey: "startsAt")
    }
}
