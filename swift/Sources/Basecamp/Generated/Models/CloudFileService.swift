// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

/// The external service a cloud file points at, embedded in every cloud file
/// response so clients can render the service's name, supporting text, and
/// example URL without shipping a hard-coded catalogue. Serialized by
/// CloudFile::Service#as_json.
public struct CloudFileService: Codable, Sendable {
    /// Short identifier for the external service — "dropbox", "google_doc",
    /// "figma", "other", … Derived from the CloudFile::Service subclass name, so it
    /// is always present. `other` accepts any well-formed HTTPS URL.
    public let code: String
    /// A representative URL for the service, suitable as an input placeholder.
    public let exampleUrl: String
    public let name: String
    /// Regular expressions the cloud file's `url` is validated against. Sending a
    /// `url` that matches none of the selected service's patterns is a 422.
    public let validPatterns: [String]
    /// Human-readable hint ("a file or folder on Dropbox"). Absent for services
    /// that declare none — CloudFile::Service::Services::Other, for one.
    public var supportingText: String?

    public init(
        code: String,
        exampleUrl: String,
        name: String,
        validPatterns: [String],
        supportingText: String? = nil
    ) {
        self.code = code
        self.exampleUrl = exampleUrl
        self.name = name
        self.validPatterns = validPatterns
        self.supportingText = supportingText
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.code = try container.decode(String.self, forKey: "code")
        self.exampleUrl = try container.decode(String.self, forKey: "exampleUrl")
        self.name = try container.decode(String.self, forKey: "name")
        self.validPatterns = try container.decode([String].self, forKey: "validPatterns")
        self.supportingText = try container.decodeIfPresent(String.self, forKey: "supportingText")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.code, forKey: "code")
        try container.encode(self.exampleUrl, forKey: "exampleUrl")
        try container.encode(self.name, forKey: "name")
        try container.encode(self.validPatterns, forKey: "validPatterns")
        try container.encodeIfPresent(self.supportingText, forKey: "supportingText")
    }
}
