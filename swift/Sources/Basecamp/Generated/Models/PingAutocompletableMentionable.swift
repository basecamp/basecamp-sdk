// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct PingAutocompletableMentionable: Codable, Sendable {
    public let gid: String
    public let name: String
    public let sgid: String
    public let type: String

    public init(
        gid: String,
        name: String,
        sgid: String,
        type: String
    ) {
        self.gid = gid
        self.name = name
        self.sgid = sgid
        self.type = type
    }
}
