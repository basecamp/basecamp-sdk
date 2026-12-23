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
    /// The project to copy a dock tool to. Applies to tools only, and wins over
    /// filing_destination_id when a request for a tool gives both.
    public var destinationProjectId: Int?
    /// The container to copy into, chosen as for MoveRecording's
    /// filing_destination_id: a container of the kind the recording sits in now,
    /// such as a to-do list, in this project or another, for a to-do. For a dock
    /// tool, the destination project's dock. Give this or destination_project_id.
    public var filingDestinationId: Int?
    /// Copy the recording's comments too. Defaults to false.
    public var includeComments: Bool?
    /// When copying into a vault, a folder inside it to put the copy in.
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
