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

public struct CreateGoogleDocumentRequest: Codable, Sendable {
    public var description: String?
    public let documentType: GoogleDocumentType
    /// active|drafted — defaults to drafted
    public var status: String?
    public var subscriptions: [Int]?
    public var title: String?
    public let url: String
    /// Whether the document is visible to the project's clients. Applies only
    /// when creating directly in the tool's vault — an item created inside a
    /// folder inherits the folder's visibility and ignores this. A client caller
    /// always creates client-visible records regardless of what is sent.
    public var visibleToClients: Bool?

    public init(
        description: String? = nil,
        documentType: GoogleDocumentType,
        status: String? = nil,
        subscriptions: [Int]? = nil,
        title: String? = nil,
        url: String,
        visibleToClients: Bool? = nil
    ) {
        self.description = description
        self.documentType = documentType
        self.status = status
        self.subscriptions = subscriptions
        self.title = title
        self.url = url
        self.visibleToClients = visibleToClients
    }
}
