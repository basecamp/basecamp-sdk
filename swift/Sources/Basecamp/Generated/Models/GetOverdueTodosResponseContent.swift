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
import BasecampSharedTimelineEvent
import BasecampSharedTodo
import BasecampSharedTodoBucket

public struct GetOverdueTodosResponseContent: Codable, Sendable {
    public var overAMonthLate: [Todo]?
    public var overAWeekLate: [Todo]?
    public var overThreeMonthsLate: [Todo]?
    public var underAWeekLate: [Todo]?

    public init(
        overAMonthLate: [Todo]? = nil,
        overAWeekLate: [Todo]? = nil,
        overThreeMonthsLate: [Todo]? = nil,
        underAWeekLate: [Todo]? = nil
    ) {
        self.overAMonthLate = overAMonthLate
        self.overAWeekLate = overAWeekLate
        self.overThreeMonthsLate = overThreeMonthsLate
        self.underAWeekLate = underAWeekLate
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.overAMonthLate = try container.decodeIfPresent([Todo].self, forKey: "overAMonthLate")
        self.overAWeekLate = try container.decodeIfPresent([Todo].self, forKey: "overAWeekLate")
        self.overThreeMonthsLate = try container.decodeIfPresent([Todo].self, forKey: "overThreeMonthsLate")
        self.underAWeekLate = try container.decodeIfPresent([Todo].self, forKey: "underAWeekLate")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encodeIfPresent(self.overAMonthLate, forKey: "overAMonthLate")
        try container.encodeIfPresent(self.overAWeekLate, forKey: "overAWeekLate")
        try container.encodeIfPresent(self.overThreeMonthsLate, forKey: "overThreeMonthsLate")
        try container.encodeIfPresent(self.underAWeekLate, forKey: "underAWeekLate")
    }
}
