// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedRecordingBucket

/// A recording's recordable type, as BC3 spells it (`recording.recordable_type`).
/// Values from bc3 app/models/concerns/recordable.rb (`Recordable::CORE_TYPES`);
/// `Recordable::TYPES` adds any configured `extra_types`, which is one more
/// reason the set is open.
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct RecordingType: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `Attachment`
    public static let attachment = RecordingType(rawValue: "Attachment")
    /// `AutolinkedImage`
    public static let autolinkedImage = RecordingType(rawValue: "AutolinkedImage")
    /// `Chat::Transcript`
    public static let chatTranscript = RecordingType(rawValue: "Chat::Transcript")
    /// `Chat::Lines::Code`
    public static let chatLinesCode = RecordingType(rawValue: "Chat::Lines::Code")
    /// `Chat::Lines::Integration`
    public static let chatLinesIntegration = RecordingType(rawValue: "Chat::Lines::Integration")
    /// `Chat::Lines::MembershipChange`
    public static let chatLinesMembershipChange = RecordingType(rawValue: "Chat::Lines::MembershipChange")
    /// `Chat::Lines::Play`
    public static let chatLinesPlay = RecordingType(rawValue: "Chat::Lines::Play")
    /// `Chat::Lines::Reimaging`
    public static let chatLinesReimaging = RecordingType(rawValue: "Chat::Lines::Reimaging")
    /// `Chat::Lines::Renaming`
    public static let chatLinesRenaming = RecordingType(rawValue: "Chat::Lines::Renaming")
    /// `Chat::Lines::RichText`
    public static let chatLinesRichText = RecordingType(rawValue: "Chat::Lines::RichText")
    /// `Chat::Lines::Text`
    public static let chatLinesText = RecordingType(rawValue: "Chat::Lines::Text")
    /// `Chat::Lines::Upload`
    public static let chatLinesUpload = RecordingType(rawValue: "Chat::Lines::Upload")
    /// `Client::Board`
    public static let clientBoard = RecordingType(rawValue: "Client::Board")
    /// `Client::Introduction`
    public static let clientIntroduction = RecordingType(rawValue: "Client::Introduction")
    /// `Client::Correspondence`
    public static let clientCorrespondence = RecordingType(rawValue: "Client::Correspondence")
    /// `Client::Forward`
    public static let clientForward = RecordingType(rawValue: "Client::Forward")
    /// `Client::Reply`
    public static let clientReply = RecordingType(rawValue: "Client::Reply")
    /// `Client::Approval`
    public static let clientApproval = RecordingType(rawValue: "Client::Approval")
    /// `Client::Approval::Response`
    public static let clientApprovalResponse = RecordingType(rawValue: "Client::Approval::Response")
    /// `CloudFile`
    public static let cloudFile = RecordingType(rawValue: "CloudFile")
    /// `Comment`
    public static let comment = RecordingType(rawValue: "Comment")
    /// `Dock`
    public static let dock = RecordingType(rawValue: "Dock")
    /// `Document`
    public static let document = RecordingType(rawValue: "Document")
    /// `Door`
    public static let door = RecordingType(rawValue: "Door")
    /// `Embed`
    public static let embed = RecordingType(rawValue: "Embed")
    /// `Gallery`
    public static let gallery = RecordingType(rawValue: "Gallery")
    /// `Gauge`
    public static let gauge = RecordingType(rawValue: "Gauge")
    /// `Gauge::Needle`
    public static let gaugeNeedle = RecordingType(rawValue: "Gauge::Needle")
    /// `GoogleDocument`
    public static let googleDocument = RecordingType(rawValue: "GoogleDocument")
    /// `Hill::Dot`
    public static let hillDot = RecordingType(rawValue: "Hill::Dot")
    /// `Hill::Version`
    public static let hillVersion = RecordingType(rawValue: "Hill::Version")
    /// `Inbox`
    public static let inbox = RecordingType(rawValue: "Inbox")
    /// `Inbox::Forward`
    public static let inboxForward = RecordingType(rawValue: "Inbox::Forward")
    /// `Inbox::Reply`
    public static let inboxReply = RecordingType(rawValue: "Inbox::Reply")
    /// `Journal`
    public static let journal = RecordingType(rawValue: "Journal")
    /// `Journal::Entry`
    public static let journalEntry = RecordingType(rawValue: "Journal::Entry")
    /// `Kanban::Boardset`
    public static let kanbanBoardset = RecordingType(rawValue: "Kanban::Boardset")
    /// `Kanban::Board`
    public static let kanbanBoard = RecordingType(rawValue: "Kanban::Board")
    /// `Kanban::Card`
    public static let kanbanCard = RecordingType(rawValue: "Kanban::Card")
    /// `Kanban::Column`
    public static let kanbanColumn = RecordingType(rawValue: "Kanban::Column")
    /// `Kanban::DoneColumn`
    public static let kanbanDoneColumn = RecordingType(rawValue: "Kanban::DoneColumn")
    /// `Kanban::NotNowColumn`
    public static let kanbanNotNowColumn = RecordingType(rawValue: "Kanban::NotNowColumn")
    /// `Kanban::OnHold`
    public static let kanbanOnHold = RecordingType(rawValue: "Kanban::OnHold")
    /// `Kanban::Step`
    public static let kanbanStep = RecordingType(rawValue: "Kanban::Step")
    /// `Kanban::Triage`
    public static let kanbanTriage = RecordingType(rawValue: "Kanban::Triage")
    /// `Kanban::Wormhole`
    public static let kanbanWormhole = RecordingType(rawValue: "Kanban::Wormhole")
    /// `Message`
    public static let message = RecordingType(rawValue: "Message")
    /// `Message::Board`
    public static let messageBoard = RecordingType(rawValue: "Message::Board")
    /// `Notebook::Note`
    public static let notebookNote = RecordingType(rawValue: "Notebook::Note")
    /// `Printout`
    public static let printout = RecordingType(rawValue: "Printout")
    /// `Questionnaire`
    public static let questionnaire = RecordingType(rawValue: "Questionnaire")
    /// `Question`
    public static let question = RecordingType(rawValue: "Question")
    /// `Question::Answer`
    public static let questionAnswer = RecordingType(rawValue: "Question::Answer")
    /// `Relay`
    public static let relay = RecordingType(rawValue: "Relay")
    /// `Schedule`
    public static let schedule = RecordingType(rawValue: "Schedule")
    /// `Schedule::Entry`
    public static let scheduleEntry = RecordingType(rawValue: "Schedule::Entry")
    /// `Schedule::Entry::Occurrence`
    public static let scheduleEntryOccurrence = RecordingType(rawValue: "Schedule::Entry::Occurrence")
    /// `Timeline`
    public static let timeline = RecordingType(rawValue: "Timeline")
    /// `Timesheet`
    public static let timesheet = RecordingType(rawValue: "Timesheet")
    /// `Timesheet::Entry`
    public static let timesheetEntry = RecordingType(rawValue: "Timesheet::Entry")
    /// `Todoset`
    public static let todoset = RecordingType(rawValue: "Todoset")
    /// `Todolist`
    public static let todolist = RecordingType(rawValue: "Todolist")
    /// `Todo`
    public static let todo = RecordingType(rawValue: "Todo")
    /// `Upload`
    public static let upload = RecordingType(rawValue: "Upload")
    /// `Vault`
    public static let vault = RecordingType(rawValue: "Vault")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [RecordingType] = [
        .attachment,
        .autolinkedImage,
        .chatTranscript,
        .chatLinesCode,
        .chatLinesIntegration,
        .chatLinesMembershipChange,
        .chatLinesPlay,
        .chatLinesReimaging,
        .chatLinesRenaming,
        .chatLinesRichText,
        .chatLinesText,
        .chatLinesUpload,
        .clientBoard,
        .clientIntroduction,
        .clientCorrespondence,
        .clientForward,
        .clientReply,
        .clientApproval,
        .clientApprovalResponse,
        .cloudFile,
        .comment,
        .dock,
        .document,
        .door,
        .embed,
        .gallery,
        .gauge,
        .gaugeNeedle,
        .googleDocument,
        .hillDot,
        .hillVersion,
        .inbox,
        .inboxForward,
        .inboxReply,
        .journal,
        .journalEntry,
        .kanbanBoardset,
        .kanbanBoard,
        .kanbanCard,
        .kanbanColumn,
        .kanbanDoneColumn,
        .kanbanNotNowColumn,
        .kanbanOnHold,
        .kanbanStep,
        .kanbanTriage,
        .kanbanWormhole,
        .message,
        .messageBoard,
        .notebookNote,
        .printout,
        .questionnaire,
        .question,
        .questionAnswer,
        .relay,
        .schedule,
        .scheduleEntry,
        .scheduleEntryOccurrence,
        .timeline,
        .timesheet,
        .timesheetEntry,
        .todoset,
        .todolist,
        .todo,
        .upload,
        .vault,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "Attachment", "AutolinkedImage", "Chat::Transcript", "Chat::Lines::Code", "Chat::Lines::Integration", "Chat::Lines::MembershipChange", "Chat::Lines::Play", "Chat::Lines::Reimaging", "Chat::Lines::Renaming", "Chat::Lines::RichText", "Chat::Lines::Text", "Chat::Lines::Upload", "Client::Board", "Client::Introduction", "Client::Correspondence", "Client::Forward", "Client::Reply", "Client::Approval", "Client::Approval::Response", "CloudFile", "Comment", "Dock", "Document", "Door", "Embed", "Gallery", "Gauge", "Gauge::Needle", "GoogleDocument", "Hill::Dot", "Hill::Version", "Inbox", "Inbox::Forward", "Inbox::Reply", "Journal", "Journal::Entry", "Kanban::Boardset", "Kanban::Board", "Kanban::Card", "Kanban::Column", "Kanban::DoneColumn", "Kanban::NotNowColumn", "Kanban::OnHold", "Kanban::Step", "Kanban::Triage", "Kanban::Wormhole", "Message", "Message::Board", "Notebook::Note", "Printout", "Questionnaire", "Question", "Question::Answer", "Relay", "Schedule", "Schedule::Entry", "Schedule::Entry::Occurrence", "Timeline", "Timesheet", "Timesheet::Entry", "Todoset", "Todolist", "Todo", "Upload", "Vault": return true
        default: return false
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { !isKnown }

    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
