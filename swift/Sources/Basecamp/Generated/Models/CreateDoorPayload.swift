// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingStatus

public struct CreateDoorPayload: Codable, Sendable {
    /// Short identifier for the external service: figma, dropbox, google_drive,
    /// github, notion, trello, slack, zoom, airtable, jira, miro, … or `other`
    /// for a generic link.
    public let service: String
    /// The address the link points to. Supply an HTTP or HTTPS URL; a value
    /// without a scheme is prefixed with `https://`.
    public let url: String
    /// Rich-text (HTML) description shown beneath the title.
    public var description: String?
    /// Name shown in the External links section. Defaults to "Untitled".
    public var title: String?

    public init(
        service: String,
        url: String,
        description: String? = nil,
        title: String? = nil
    ) {
        self.service = service
        self.url = url
        self.description = description
        self.title = title
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.service = try container.decode(String.self, forKey: "service")
        self.url = try container.decode(String.self, forKey: "url")
        self.description = try container.decodeIfPresent(String.self, forKey: "description")
        self.title = try container.decodeIfPresent(String.self, forKey: "title")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.service, forKey: "service")
        try container.encode(self.url, forKey: "url")
        try container.encodeIfPresent(self.description, forKey: "description")
        try container.encodeIfPresent(self.title, forKey: "title")
    }
}
