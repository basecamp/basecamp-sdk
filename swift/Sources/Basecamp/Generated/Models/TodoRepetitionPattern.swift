// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket

public struct TodoRepetitionPattern: Codable, Sendable {
    public let frequency: RecurrenceFrequency
    public var days: [Int32]?
    public var monthInterval: Int32?
    public var weekInstance: Int32?
    public var weekInterval: Int32?

    public init(
        frequency: RecurrenceFrequency,
        days: [Int32]? = nil,
        monthInterval: Int32? = nil,
        weekInstance: Int32? = nil,
        weekInterval: Int32? = nil
    ) {
        self.frequency = frequency
        self.days = days
        self.monthInterval = monthInterval
        self.weekInstance = weekInstance
        self.weekInterval = weekInterval
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.frequency = try container.decode(RecurrenceFrequency.self, forKey: "frequency")
        self.days = try container.decodeIfPresent([Int32].self, forKey: "days")
        self.monthInterval = try container.decodeIfPresent(Int32.self, forKey: "monthInterval")
        self.weekInstance = try container.decodeIfPresent(Int32.self, forKey: "weekInstance")
        self.weekInterval = try container.decodeIfPresent(Int32.self, forKey: "weekInterval")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.frequency, forKey: "frequency")
        try container.encodeIfPresent(self.days, forKey: "days")
        try container.encodeIfPresent(self.monthInterval, forKey: "monthInterval")
        try container.encodeIfPresent(self.weekInstance, forKey: "weekInstance")
        try container.encodeIfPresent(self.weekInterval, forKey: "weekInterval")
    }
}
