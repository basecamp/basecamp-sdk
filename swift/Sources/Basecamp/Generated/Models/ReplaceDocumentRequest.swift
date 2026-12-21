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

public struct ReplaceDocumentRequest: Codable, Sendable {
    public var content: String?
    public var contentVersion: String?
    public var title: String?

    public init(content: String? = nil, contentVersion: String? = nil, title: String? = nil) {
        self.content = content
        self.contentVersion = contentVersion
        self.title = title
    }
}
