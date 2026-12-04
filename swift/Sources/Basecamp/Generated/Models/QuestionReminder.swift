// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct QuestionReminder: Codable, Sendable {
    public var groupOn: CalendarDate?
    public var question: Question?
    public var remindAt: Timestamp?
    public var reminderId: Int?

    public init(
        groupOn: CalendarDate? = nil,
        question: Question? = nil,
        remindAt: Timestamp? = nil,
        reminderId: Int? = nil
    ) {
        self.groupOn = groupOn
        self.question = question
        self.remindAt = remindAt
        self.reminderId = reminderId
    }
}
