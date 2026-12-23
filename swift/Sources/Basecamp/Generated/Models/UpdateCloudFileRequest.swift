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

public struct UpdateCloudFileRequest: Codable, Sendable {
    public var description: String?
    /// Short identifier for the external service — "dropbox", "google_doc",
    /// "figma", "other", … Derived from the CloudFile::Service subclass name, so it
    /// is always present. `other` accepts any well-formed HTTPS URL.
    public let service: String
    public var subscriptions: [Int]?
    public var title: String?
    public let url: String

    public init(
        description: String? = nil,
        service: String,
        subscriptions: [Int]? = nil,
        title: String? = nil,
        url: String
    ) {
        self.description = description
        self.service = service
        self.subscriptions = subscriptions
        self.title = title
        self.url = url
    }
}
