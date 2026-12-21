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

public struct UpdateMessageRequest: Codable, Sendable {
    public var categoryId: Int?
    public var content: String?
    public var contentVersion: String?
    public var status: String?
    public var subject: String?

    public init(
        categoryId: Int? = nil,
        content: String? = nil,
        contentVersion: String? = nil,
        status: String? = nil,
        subject: String? = nil
    ) {
        self.categoryId = categoryId
        self.content = content
        self.contentVersion = contentVersion
        self.status = status
        self.subject = subject
    }
}
