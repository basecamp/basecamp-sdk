// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct CreateMessageRequest: Codable, Sendable {
    public var categoryId: Int?
    public var content: String?
    /// active|drafted
    public var status: String?
    public let subject: String
    public var subscriptions: [Int]?
    public var visibleToClients: Bool?

    public init(
        categoryId: Int? = nil,
        content: String? = nil,
        status: String? = nil,
        subject: String,
        subscriptions: [Int]? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.categoryId = categoryId
        self.content = content
        self.status = status
        self.subject = subject
        self.subscriptions = subscriptions
        self.visibleToClients = visibleToClients
    }
}
