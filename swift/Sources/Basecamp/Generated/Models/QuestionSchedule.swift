// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct QuestionSchedule: Codable, Sendable {
    public var days: [Int32]?
    public var endDate: CalendarDate?
    public var frequency: String?
    public var hour: Int32?
    public var minute: Int32?
    public var monthInterval: Int32?
    public var startDate: CalendarDate?
    public var weekInstance: Int32?
    public var weekInterval: Int32?

    public init(
        days: [Int32]? = nil,
        endDate: CalendarDate? = nil,
        frequency: String? = nil,
        hour: Int32? = nil,
        minute: Int32? = nil,
        monthInterval: Int32? = nil,
        startDate: CalendarDate? = nil,
        weekInstance: Int32? = nil,
        weekInterval: Int32? = nil
    ) {
        self.days = days
        self.endDate = endDate
        self.frequency = frequency
        self.hour = hour
        self.minute = minute
        self.monthInterval = monthInterval
        self.startDate = startDate
        self.weekInstance = weekInstance
        self.weekInterval = weekInterval
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.days = try container.decodeIfPresent([Int32].self, forKey: "days")
        self.endDate = try container.decodeIfPresent(CalendarDate.self, forKey: "endDate")
        self.frequency = try container.decodeIfPresent(String.self, forKey: "frequency")
        self.hour = try container.decodeIfPresent(Int32.self, forKey: "hour")
        self.minute = try container.decodeIfPresent(Int32.self, forKey: "minute")
        self.monthInterval = try container.decodeIfPresent(Int32.self, forKey: "monthInterval")
        self.startDate = try container.decodeIfPresent(CalendarDate.self, forKey: "startDate")
        self.weekInstance = try container.decodeIfPresent(Int32.self, forKey: "weekInstance")
        self.weekInterval = try container.decodeIfPresent(Int32.self, forKey: "weekInterval")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.days, forKey: "days")
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.frequency, forKey: "frequency")
        try container.encodeIfPresent(self.hour, forKey: "hour")
        try container.encodeIfPresent(self.minute, forKey: "minute")
        try container.encodeIfPresent(self.monthInterval, forKey: "monthInterval")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
        try container.encodeIfPresent(self.weekInstance, forKey: "weekInstance")
        try container.encodeIfPresent(self.weekInterval, forKey: "weekInterval")
    }
}
