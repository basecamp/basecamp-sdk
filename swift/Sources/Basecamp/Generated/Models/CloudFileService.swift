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

public struct CloudFileService: Codable, Sendable {
    public let code: String
    public let exampleUrl: String
    public let name: String
    public let validPatterns: [String]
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
