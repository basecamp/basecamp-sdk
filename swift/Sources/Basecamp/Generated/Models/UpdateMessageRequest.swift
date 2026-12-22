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
    /// Unset leaves it unchanged, ``IdChange/to(_:)`` sets it, and ``IdChange/clear`` removes it.
    public var categoryId: IdChange?
    public var content: String?
    public var contentVersion: String?
    public var status: String?
    public var subject: String?

    public init(
        categoryId: IdChange? = nil,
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

    /// Takes `categoryId` as a plain id: an id sets it, and nil leaves it unchanged.
    @_disfavoredOverload
    public init(
        categoryId: Int?,
        content: String? = nil,
        contentVersion: String? = nil,
        status: String? = nil,
        subject: String? = nil
    ) {
        self.init(
            categoryId: categoryId.map(IdChange.to),
            content: content,
            contentVersion: contentVersion,
            status: status,
            subject: subject
        )
    }
}
