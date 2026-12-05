// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct SetCardStepCompletionRequest: Codable, Sendable {
    public let completion: String

    public init(completion: String) {
        self.completion = completion
    }
}
