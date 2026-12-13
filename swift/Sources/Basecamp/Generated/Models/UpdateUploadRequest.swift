// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct UpdateUploadRequest: Codable, Sendable {
    public var baseName: String?
    public var description: String?

    public init(baseName: String? = nil, description: String? = nil) {
        self.baseName = baseName
        self.description = description
    }
}
