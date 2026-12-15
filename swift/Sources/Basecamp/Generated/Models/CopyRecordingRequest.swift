// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedDoorService
import BasecampSharedFilingStatus
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

public struct CopyRecordingRequest: Codable, Sendable {
    public var destinationProjectId: Int?
    public var filingDestinationId: Int?
    public var includeComments: Bool?
    public var parentId: Int?

    public init(
        destinationProjectId: Int? = nil,
        filingDestinationId: Int? = nil,
        includeComments: Bool? = nil,
        parentId: Int? = nil
    ) {
        self.destinationProjectId = destinationProjectId
        self.filingDestinationId = filingDestinationId
        self.includeComments = includeComments
        self.parentId = parentId
    }
}
