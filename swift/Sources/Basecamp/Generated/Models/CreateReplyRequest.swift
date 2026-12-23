// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampMyAssignments
import BasecampPings
import BasecampSharedPerson

public struct CreateReplyRequest: Codable, Sendable {
    /// The reply's text: the new comment's content, or the new chat line's.
    public let content: String

    public init(content: String) {
        self.content = content
    }
}
