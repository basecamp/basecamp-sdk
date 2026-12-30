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

public struct MoveRecordingRequest: Codable, Sendable {
    /// The project to move a dock tool to. Applies to tools only, and wins over
    /// filing_destination_id when a request for a tool gives both.
    public var destinationProjectId: Int?
    /// The container to move into, of the kind the recording sits in now: a card
    /// table for a card, a message board for a message, a vault for a document,
    /// upload, cloud file, Google document or folder, a schedule for a schedule
    /// entry, a questionnaire for a check-in question, a question, in this project
    /// or another, for a check-in answer, an inbox for an email forward, a to-do
    /// set for a to-do list, and a to-do list, in this project or another, for a
    /// to-do or to-do list group. For a dock tool, the
    /// destination project's dock. Give this or destination_project_id.
    public var filingDestinationId: Int?
    /// When moving into a vault, a folder inside it to put the recording in.
    public var parentId: Int?

    public init(destinationProjectId: Int? = nil, filingDestinationId: Int? = nil, parentId: Int? = nil) {
        self.destinationProjectId = destinationProjectId
        self.filingDestinationId = filingDestinationId
        self.parentId = parentId
    }
}
