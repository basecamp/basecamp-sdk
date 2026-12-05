// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct UpdateQuestionNotificationSettingsResponseContent: Codable, Sendable {
    public var responding: Bool?
    public var subscribed: Bool?

    public init(responding: Bool? = nil, subscribed: Bool? = nil) {
        self.responding = responding
        self.subscribed = subscribed
    }
}
