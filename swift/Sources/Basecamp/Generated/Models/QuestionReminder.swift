// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct QuestionReminder: Codable, Sendable {
    public var groupOn: CalendarDate?
    public var question: Question?
    public var remindAt: Date?
    public var reminderId: Int?

    public init(
        groupOn: CalendarDate? = nil,
        question: Question? = nil,
        remindAt: Date? = nil,
        reminderId: Int? = nil
    ) {
        self.groupOn = groupOn
        self.question = question
        self.remindAt = remindAt
        self.reminderId = reminderId
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.groupOn = try container.decodeIfPresent(CalendarDate.self, forKey: "groupOn")
        self.question = try container.decodeIfPresent(Question.self, forKey: "question")
        self.remindAt = try container.decodeWireInstantIfPresent(forKey: "remindAt")
        self.reminderId = try container.decodeIfPresent(Int.self, forKey: "reminderId")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.groupOn, forKey: "groupOn")
        try container.encodeIfPresent(self.question, forKey: "question")
        try container.encodeWireInstantIfPresent(self.remindAt, forKey: "remindAt")
        try container.encodeIfPresent(self.reminderId, forKey: "reminderId")
    }
}
