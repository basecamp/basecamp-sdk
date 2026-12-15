// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct PingLinks: Codable, Sendable {
    public let files: String
    public let lines: String

    public init(files: String, lines: String) {
        self.files = files
        self.lines = lines
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.files = try container.decode(String.self, forKey: "files")
        self.lines = try container.decode(String.self, forKey: "lines")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.files, forKey: "files")
        try container.encode(self.lines, forKey: "lines")
    }
}
