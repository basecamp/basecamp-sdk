// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

/// The Ping's Campfire endpoints, so a client need not derive them from
/// `room_url`. The wire object also repeats `url`, `app_url`, `bookmark_url`
/// and `edit_title_url` as `self`, `app`, `bookmark` and `edit_title`; those
/// are read from the Ping's own fields.
public struct PingLinks: Codable, Sendable {
    /// The Campfire's uploads.
    public let files: String
    /// The Campfire's lines (`/buckets/{bucketId}/chats/{campfireId}/lines.json`).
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
