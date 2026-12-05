// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct CreateQuestionRequest: Codable, Sendable {
    public let schedule: QuestionScheduleInput
    public let title: String
    public var visibleToClients: Bool?

    public init(schedule: QuestionScheduleInput, title: String, visibleToClients: Bool? = nil) {
        self.schedule = schedule
        self.title = title
        self.visibleToClients = visibleToClients
    }
}
