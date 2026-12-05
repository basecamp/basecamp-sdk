// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct UpcomingAssignableParent: Codable, Sendable {
    public let id: Int
    public let title: String

    public init(id: Int, title: String) {
        self.id = id
        self.title = title
    }
}
