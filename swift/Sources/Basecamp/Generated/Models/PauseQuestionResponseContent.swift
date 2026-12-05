// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct PauseQuestionResponseContent: Codable, Sendable {
    public var paused: Bool?

    public init(paused: Bool? = nil) {
        self.paused = paused
    }
}
