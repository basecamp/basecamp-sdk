// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct MarkAsReadRequest: Codable, Sendable {
    /// Array of readable_sgid values identifying the items to mark as read.
    /// At most 500 per request.
    public let readables: [String]

    public init(readables: [String]) {
        self.readables = readables
    }
}
