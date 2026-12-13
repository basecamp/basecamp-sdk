// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct CreateCampfireLineRequest: Codable, Sendable {
    public let content: String
    public var contentType: String?
    public var excerpt: String?
    public var originalId: Int?
    public var uuid: String?

    public init(
        content: String,
        contentType: String? = nil,
        excerpt: String? = nil,
        originalId: Int? = nil,
        uuid: String? = nil
    ) {
        self.content = content
        self.contentType = contentType
        self.excerpt = excerpt
        self.originalId = originalId
        self.uuid = uuid
    }
}
