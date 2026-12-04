// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct HillChartDotPosition: Codable, Sendable {
    public let id: Int
    public let position: Int32

    public init(id: Int, position: Int32) {
        self.id = id
        self.position = position
    }
}
