// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType

public struct CreateToolRequest: Codable, Sendable {
    /// Title for the new tool. When omitted, Basecamp assigns the next available default title for the tool type.
    public var title: String?
    /// Tool type to add to the project dock. Values: Chat::Transcript|Inbox|Kanban::Board|Message::Board|Questionnaire|Schedule|Todoset|Vault.
    public let toolType: String
    /// Create the tool already visible to clients. Honored only for tool types that manage their own client visibility (Chat::Transcript, Kanban::Board), which otherwise start hidden; every other tool type ignores it and inherits the project default.
    public var visibleToClients: Bool?

    public init(title: String? = nil, toolType: String, visibleToClients: Bool? = nil) {
        self.title = title
        self.toolType = toolType
        self.visibleToClients = visibleToClients
    }
}
