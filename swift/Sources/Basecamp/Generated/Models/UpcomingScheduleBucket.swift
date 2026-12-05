// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct UpcomingScheduleBucket: Codable, Sendable {
    public let id: Int
    public let name: String

    public init(id: Int, name: String) {
        self.id = id
        self.name = name
    }
}
