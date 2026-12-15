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
    public var status: String?
    public var subscriptions: [Int]?
    public var title: String?
    public let url: String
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
