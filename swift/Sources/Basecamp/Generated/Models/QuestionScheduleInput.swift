// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

/// The schedule a question is created or updated with. BC3 reads the time of
/// day as a string ("5:00pm"); hour and minute appear only in responses.
public struct QuestionScheduleInput: Codable, Sendable {
    public var days: [Int32]?
    public var frequency: String?
    public var startDate: String?
    public var timeOfDay: String?
    public var weekInstance: Int32?

    public init(
        days: [Int32]? = nil,
        frequency: String? = nil,
        startDate: String? = nil,
        timeOfDay: String? = nil,
        weekInstance: Int32? = nil
    ) {
        self.days = days
        self.frequency = frequency
        self.startDate = startDate
        self.timeOfDay = timeOfDay
        self.weekInstance = weekInstance
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.days = try container.decodeIfPresent([Int32].self, forKey: "days")
        self.frequency = try container.decodeIfPresent(String.self, forKey: "frequency")
        self.startDate = try container.decodeIfPresent(String.self, forKey: "startDate")
        self.timeOfDay = try container.decodeIfPresent(String.self, forKey: "timeOfDay")
        self.weekInstance = try container.decodeIfPresent(Int32.self, forKey: "weekInstance")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.days, forKey: "days")
        try container.encodeIfPresent(self.frequency, forKey: "frequency")
        try container.encodeIfPresent(self.startDate, forKey: "startDate")
        try container.encodeIfPresent(self.timeOfDay, forKey: "timeOfDay")
        try container.encodeIfPresent(self.weekInstance, forKey: "weekInstance")
    }
}
