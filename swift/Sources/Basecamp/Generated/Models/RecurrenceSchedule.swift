// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct RecurrenceSchedule: Codable, Sendable {
    public let frequency: RecurrenceFrequency
    public let hour: Int32
    public let minute: Int32
    public let startDate: CalendarDate
    public var days: [Int32]?
    public var duration: Int32?
    public var endDate: CalendarDate?
    public var monthInterval: Int32?
    public var weekInstance: Int32?
    public var weekInterval: Int32?

    public init(
        frequency: RecurrenceFrequency,
        hour: Int32,
        minute: Int32,
        startDate: CalendarDate,
        days: [Int32]? = nil,
        duration: Int32? = nil,
        endDate: CalendarDate? = nil,
        monthInterval: Int32? = nil,
        weekInstance: Int32? = nil,
        weekInterval: Int32? = nil
    ) {
        self.frequency = frequency
        self.hour = hour
        self.minute = minute
        self.startDate = startDate
        self.days = days
        self.duration = duration
        self.endDate = endDate
        self.monthInterval = monthInterval
        self.weekInstance = weekInstance
        self.weekInterval = weekInterval
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.frequency = try container.decode(RecurrenceFrequency.self, forKey: "frequency")
        self.hour = try container.decode(Int32.self, forKey: "hour")
        self.minute = try container.decode(Int32.self, forKey: "minute")
        self.startDate = try container.decode(CalendarDate.self, forKey: "startDate")
        self.days = try container.decodeIfPresent([Int32].self, forKey: "days")
        self.duration = try container.decodeIfPresent(Int32.self, forKey: "duration")
        self.endDate = try container.decodeIfPresent(CalendarDate.self, forKey: "endDate")
        self.monthInterval = try container.decodeIfPresent(Int32.self, forKey: "monthInterval")
        self.weekInstance = try container.decodeIfPresent(Int32.self, forKey: "weekInstance")
        self.weekInterval = try container.decodeIfPresent(Int32.self, forKey: "weekInterval")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.frequency, forKey: "frequency")
        try container.encode(self.hour, forKey: "hour")
        try container.encode(self.minute, forKey: "minute")
        try container.encode(self.startDate, forKey: "startDate")
        try container.encodeIfPresent(self.days, forKey: "days")
        try container.encodeIfPresent(self.duration, forKey: "duration")
        try container.encodeIfPresent(self.endDate, forKey: "endDate")
        try container.encodeIfPresent(self.monthInterval, forKey: "monthInterval")
        try container.encodeIfPresent(self.weekInstance, forKey: "weekInstance")
        try container.encodeIfPresent(self.weekInterval, forKey: "weekInterval")
    }
}
