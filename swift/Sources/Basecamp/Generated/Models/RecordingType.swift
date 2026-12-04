// @generated from OpenAPI spec — do not edit directly
import Foundation

/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes as `.unknown` with the raw string, never as an error,
/// and encodes back unchanged. `init(rawValue:)` never fails; `allKnown` lists
/// the values this SDK was generated with.
public enum RecordingType: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// `Attachment`
    case attachment
    /// `AutolinkedImage`
    case autolinkedImage
    /// `Chat::Transcript`
    case chatTranscript
    /// `Chat::Lines::Code`
    case chatLinesCode
    /// `Chat::Lines::Integration`
    case chatLinesIntegration
    /// `Chat::Lines::MembershipChange`
    case chatLinesMembershipChange
    /// `Chat::Lines::Play`
    case chatLinesPlay
    /// `Chat::Lines::Reimaging`
    case chatLinesReimaging
    /// `Chat::Lines::Renaming`
    case chatLinesRenaming
    /// `Chat::Lines::RichText`
    case chatLinesRichText
    /// `Chat::Lines::Text`
    case chatLinesText
    /// `Chat::Lines::Upload`
    case chatLinesUpload
    /// `Client::Board`
    case clientBoard
    /// `Client::Introduction`
    case clientIntroduction
    /// `Client::Correspondence`
    case clientCorrespondence
    /// `Client::Forward`
    case clientForward
    /// `Client::Reply`
    case clientReply
    /// `Client::Approval`
    case clientApproval
    /// `Client::Approval::Response`
    case clientApprovalResponse
    /// `CloudFile`
    case cloudFile
    /// `Comment`
    case comment
    /// `Dock`
    case dock
    /// `Document`
    case document
    /// `Door`
    case door
    /// `Embed`
    case embed
    /// `Gallery`
    case gallery
    /// `Gauge`
    case gauge
    /// `Gauge::Needle`
    case gaugeNeedle
    /// `GoogleDocument`
    case googleDocument
    /// `Hill::Dot`
    case hillDot
    /// `Hill::Version`
    case hillVersion
    /// `Inbox`
    case inbox
    /// `Inbox::Forward`
    case inboxForward
    /// `Inbox::Reply`
    case inboxReply
    /// `Journal`
    case journal
    /// `Journal::Entry`
    case journalEntry
    /// `Kanban::Boardset`
    case kanbanBoardset
    /// `Kanban::Board`
    case kanbanBoard
    /// `Kanban::Card`
    case kanbanCard
    /// `Kanban::Column`
    case kanbanColumn
    /// `Kanban::DoneColumn`
    case kanbanDoneColumn
    /// `Kanban::NotNowColumn`
    case kanbanNotNowColumn
    /// `Kanban::OnHold`
    case kanbanOnHold
    /// `Kanban::Step`
    case kanbanStep
    /// `Kanban::Triage`
    case kanbanTriage
    /// `Kanban::Wormhole`
    case kanbanWormhole
    /// `Message`
    case message
    /// `Message::Board`
    case messageBoard
    /// `Notebook::Note`
    case notebookNote
    /// `Printout`
    case printout
    /// `Questionnaire`
    case questionnaire
    /// `Question`
    case question
    /// `Question::Answer`
    case questionAnswer
    /// `Relay`
    case relay
    /// `Schedule`
    case schedule
    /// `Schedule::Entry`
    case scheduleEntry
    /// `Schedule::Entry::Occurrence`
    case scheduleEntryOccurrence
    /// `Timeline`
    case timeline
    /// `Timesheet`
    case timesheet
    /// `Timesheet::Entry`
    case timesheetEntry
    /// `Todoset`
    case todoset
    /// `Todolist`
    case todolist
    /// `Todo`
    case todo
    /// `Upload`
    case upload
    /// `Vault`
    case vault
    /// A value outside the list above, kept exactly as the server sent it.
    case unknown(String)

    /// Every known case, in the order the spec lists them.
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

    /// Never fails: a known value is its case, anything else is `.unknown`.
    public init(rawValue: String) {
        switch rawValue {
        case "Attachment": self = .attachment
        case "AutolinkedImage": self = .autolinkedImage
        case "Chat::Transcript": self = .chatTranscript
        case "Chat::Lines::Code": self = .chatLinesCode
        case "Chat::Lines::Integration": self = .chatLinesIntegration
        case "Chat::Lines::MembershipChange": self = .chatLinesMembershipChange
        case "Chat::Lines::Play": self = .chatLinesPlay
        case "Chat::Lines::Reimaging": self = .chatLinesReimaging
        case "Chat::Lines::Renaming": self = .chatLinesRenaming
        case "Chat::Lines::RichText": self = .chatLinesRichText
        case "Chat::Lines::Text": self = .chatLinesText
        case "Chat::Lines::Upload": self = .chatLinesUpload
        case "Client::Board": self = .clientBoard
        case "Client::Introduction": self = .clientIntroduction
        case "Client::Correspondence": self = .clientCorrespondence
        case "Client::Forward": self = .clientForward
        case "Client::Reply": self = .clientReply
        case "Client::Approval": self = .clientApproval
        case "Client::Approval::Response": self = .clientApprovalResponse
        case "CloudFile": self = .cloudFile
        case "Comment": self = .comment
        case "Dock": self = .dock
        case "Document": self = .document
        case "Door": self = .door
        case "Embed": self = .embed
        case "Gallery": self = .gallery
        case "Gauge": self = .gauge
        case "Gauge::Needle": self = .gaugeNeedle
        case "GoogleDocument": self = .googleDocument
        case "Hill::Dot": self = .hillDot
        case "Hill::Version": self = .hillVersion
        case "Inbox": self = .inbox
        case "Inbox::Forward": self = .inboxForward
        case "Inbox::Reply": self = .inboxReply
        case "Journal": self = .journal
        case "Journal::Entry": self = .journalEntry
        case "Kanban::Boardset": self = .kanbanBoardset
        case "Kanban::Board": self = .kanbanBoard
        case "Kanban::Card": self = .kanbanCard
        case "Kanban::Column": self = .kanbanColumn
        case "Kanban::DoneColumn": self = .kanbanDoneColumn
        case "Kanban::NotNowColumn": self = .kanbanNotNowColumn
        case "Kanban::OnHold": self = .kanbanOnHold
        case "Kanban::Step": self = .kanbanStep
        case "Kanban::Triage": self = .kanbanTriage
        case "Kanban::Wormhole": self = .kanbanWormhole
        case "Message": self = .message
        case "Message::Board": self = .messageBoard
        case "Notebook::Note": self = .notebookNote
        case "Printout": self = .printout
        case "Questionnaire": self = .questionnaire
        case "Question": self = .question
        case "Question::Answer": self = .questionAnswer
        case "Relay": self = .relay
        case "Schedule": self = .schedule
        case "Schedule::Entry": self = .scheduleEntry
        case "Schedule::Entry::Occurrence": self = .scheduleEntryOccurrence
        case "Timeline": self = .timeline
        case "Timesheet": self = .timesheet
        case "Timesheet::Entry": self = .timesheetEntry
        case "Todoset": self = .todoset
        case "Todolist": self = .todolist
        case "Todo": self = .todo
        case "Upload": self = .upload
        case "Vault": self = .vault
        default: self = .unknown(rawValue)
        }
    }

    /// The wire string.
    public var rawValue: String {
        switch self {
        case .attachment: return "Attachment"
        case .autolinkedImage: return "AutolinkedImage"
        case .chatTranscript: return "Chat::Transcript"
        case .chatLinesCode: return "Chat::Lines::Code"
        case .chatLinesIntegration: return "Chat::Lines::Integration"
        case .chatLinesMembershipChange: return "Chat::Lines::MembershipChange"
        case .chatLinesPlay: return "Chat::Lines::Play"
        case .chatLinesReimaging: return "Chat::Lines::Reimaging"
        case .chatLinesRenaming: return "Chat::Lines::Renaming"
        case .chatLinesRichText: return "Chat::Lines::RichText"
        case .chatLinesText: return "Chat::Lines::Text"
        case .chatLinesUpload: return "Chat::Lines::Upload"
        case .clientBoard: return "Client::Board"
        case .clientIntroduction: return "Client::Introduction"
        case .clientCorrespondence: return "Client::Correspondence"
        case .clientForward: return "Client::Forward"
        case .clientReply: return "Client::Reply"
        case .clientApproval: return "Client::Approval"
        case .clientApprovalResponse: return "Client::Approval::Response"
        case .cloudFile: return "CloudFile"
        case .comment: return "Comment"
        case .dock: return "Dock"
        case .document: return "Document"
        case .door: return "Door"
        case .embed: return "Embed"
        case .gallery: return "Gallery"
        case .gauge: return "Gauge"
        case .gaugeNeedle: return "Gauge::Needle"
        case .googleDocument: return "GoogleDocument"
        case .hillDot: return "Hill::Dot"
        case .hillVersion: return "Hill::Version"
        case .inbox: return "Inbox"
        case .inboxForward: return "Inbox::Forward"
        case .inboxReply: return "Inbox::Reply"
        case .journal: return "Journal"
        case .journalEntry: return "Journal::Entry"
        case .kanbanBoardset: return "Kanban::Boardset"
        case .kanbanBoard: return "Kanban::Board"
        case .kanbanCard: return "Kanban::Card"
        case .kanbanColumn: return "Kanban::Column"
        case .kanbanDoneColumn: return "Kanban::DoneColumn"
        case .kanbanNotNowColumn: return "Kanban::NotNowColumn"
        case .kanbanOnHold: return "Kanban::OnHold"
        case .kanbanStep: return "Kanban::Step"
        case .kanbanTriage: return "Kanban::Triage"
        case .kanbanWormhole: return "Kanban::Wormhole"
        case .message: return "Message"
        case .messageBoard: return "Message::Board"
        case .notebookNote: return "Notebook::Note"
        case .printout: return "Printout"
        case .questionnaire: return "Questionnaire"
        case .question: return "Question"
        case .questionAnswer: return "Question::Answer"
        case .relay: return "Relay"
        case .schedule: return "Schedule"
        case .scheduleEntry: return "Schedule::Entry"
        case .scheduleEntryOccurrence: return "Schedule::Entry::Occurrence"
        case .timeline: return "Timeline"
        case .timesheet: return "Timesheet"
        case .timesheetEntry: return "Timesheet::Entry"
        case .todoset: return "Todoset"
        case .todolist: return "Todolist"
        case .todo: return "Todo"
        case .upload: return "Upload"
        case .vault: return "Vault"
        case .unknown(let value): return value
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { RecordingType(rawValue: rawValue).isUnknownCase }

    private var isUnknownCase: Bool {
        if case .unknown = self { return true }
        return false
    }

    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static func == (lhs: RecordingType, rhs: RecordingType) -> Bool { lhs.rawValue == rhs.rawValue }

    public func hash(into hasher: inout Hasher) { hasher.combine(rawValue) }
}
