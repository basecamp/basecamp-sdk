package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmInline
import kotlinx.serialization.Serializable

/**
 * A recording's recordable type, as BC3 spells it (`recording.recordable_type`).
 * Values from bc3 app/models/concerns/recordable.rb (`Recordable::CORE_TYPES`);
 * `Recordable::TYPES` adds any configured `extra_types`, which is one more
 * reason the set is open.
 * Open: BC3 can add a value, and every SDK decodes one it does not know into an
 * unknown case that keeps the raw string (SPEC.md §10, Open Enums).
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. Construct one from any string to send a value the
 * SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
@JvmInline
value class RecordingType(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "Attachment" */
        val ATTACHMENT: RecordingType = RecordingType("Attachment")

        /** "AutolinkedImage" */
        val AUTOLINKED_IMAGE: RecordingType = RecordingType("AutolinkedImage")

        /** "Chat::Transcript" */
        val CHAT_TRANSCRIPT: RecordingType = RecordingType("Chat::Transcript")

        /** "Chat::Lines::Code" */
        val CHAT_LINES_CODE: RecordingType = RecordingType("Chat::Lines::Code")

        /** "Chat::Lines::Integration" */
        val CHAT_LINES_INTEGRATION: RecordingType = RecordingType("Chat::Lines::Integration")

        /** "Chat::Lines::MembershipChange" */
        val CHAT_LINES_MEMBERSHIP_CHANGE: RecordingType = RecordingType("Chat::Lines::MembershipChange")

        /** "Chat::Lines::Play" */
        val CHAT_LINES_PLAY: RecordingType = RecordingType("Chat::Lines::Play")

        /** "Chat::Lines::Reimaging" */
        val CHAT_LINES_REIMAGING: RecordingType = RecordingType("Chat::Lines::Reimaging")

        /** "Chat::Lines::Renaming" */
        val CHAT_LINES_RENAMING: RecordingType = RecordingType("Chat::Lines::Renaming")

        /** "Chat::Lines::RichText" */
        val CHAT_LINES_RICH_TEXT: RecordingType = RecordingType("Chat::Lines::RichText")

        /** "Chat::Lines::Text" */
        val CHAT_LINES_TEXT: RecordingType = RecordingType("Chat::Lines::Text")

        /** "Chat::Lines::Upload" */
        val CHAT_LINES_UPLOAD: RecordingType = RecordingType("Chat::Lines::Upload")

        /** "Client::Board" */
        val CLIENT_BOARD: RecordingType = RecordingType("Client::Board")

        /** "Client::Introduction" */
        val CLIENT_INTRODUCTION: RecordingType = RecordingType("Client::Introduction")

        /** "Client::Correspondence" */
        val CLIENT_CORRESPONDENCE: RecordingType = RecordingType("Client::Correspondence")

        /** "Client::Forward" */
        val CLIENT_FORWARD: RecordingType = RecordingType("Client::Forward")

        /** "Client::Reply" */
        val CLIENT_REPLY: RecordingType = RecordingType("Client::Reply")

        /** "Client::Approval" */
        val CLIENT_APPROVAL: RecordingType = RecordingType("Client::Approval")

        /** "Client::Approval::Response" */
        val CLIENT_APPROVAL_RESPONSE: RecordingType = RecordingType("Client::Approval::Response")

        /** "CloudFile" */
        val CLOUD_FILE: RecordingType = RecordingType("CloudFile")

        /** "Comment" */
        val COMMENT: RecordingType = RecordingType("Comment")

        /** "Dock" */
        val DOCK: RecordingType = RecordingType("Dock")

        /** "Document" */
        val DOCUMENT: RecordingType = RecordingType("Document")

        /** "Door" */
        val DOOR: RecordingType = RecordingType("Door")

        /** "Embed" */
        val EMBED: RecordingType = RecordingType("Embed")

        /** "Gallery" */
        val GALLERY: RecordingType = RecordingType("Gallery")

        /** "Gauge" */
        val GAUGE: RecordingType = RecordingType("Gauge")

        /** "Gauge::Needle" */
        val GAUGE_NEEDLE: RecordingType = RecordingType("Gauge::Needle")

        /** "GoogleDocument" */
        val GOOGLE_DOCUMENT: RecordingType = RecordingType("GoogleDocument")

        /** "Hill::Dot" */
        val HILL_DOT: RecordingType = RecordingType("Hill::Dot")

        /** "Hill::Version" */
        val HILL_VERSION: RecordingType = RecordingType("Hill::Version")

        /** "Inbox" */
        val INBOX: RecordingType = RecordingType("Inbox")

        /** "Inbox::Forward" */
        val INBOX_FORWARD: RecordingType = RecordingType("Inbox::Forward")

        /** "Inbox::Reply" */
        val INBOX_REPLY: RecordingType = RecordingType("Inbox::Reply")

        /** "Journal" */
        val JOURNAL: RecordingType = RecordingType("Journal")

        /** "Journal::Entry" */
        val JOURNAL_ENTRY: RecordingType = RecordingType("Journal::Entry")

        /** "Kanban::Boardset" */
        val KANBAN_BOARDSET: RecordingType = RecordingType("Kanban::Boardset")

        /** "Kanban::Board" */
        val KANBAN_BOARD: RecordingType = RecordingType("Kanban::Board")

        /** "Kanban::Card" */
        val KANBAN_CARD: RecordingType = RecordingType("Kanban::Card")

        /** "Kanban::Column" */
        val KANBAN_COLUMN: RecordingType = RecordingType("Kanban::Column")

        /** "Kanban::DoneColumn" */
        val KANBAN_DONE_COLUMN: RecordingType = RecordingType("Kanban::DoneColumn")

        /** "Kanban::NotNowColumn" */
        val KANBAN_NOT_NOW_COLUMN: RecordingType = RecordingType("Kanban::NotNowColumn")

        /** "Kanban::OnHold" */
        val KANBAN_ON_HOLD: RecordingType = RecordingType("Kanban::OnHold")

        /** "Kanban::Step" */
        val KANBAN_STEP: RecordingType = RecordingType("Kanban::Step")

        /** "Kanban::Triage" */
        val KANBAN_TRIAGE: RecordingType = RecordingType("Kanban::Triage")

        /** "Kanban::Wormhole" */
        val KANBAN_WORMHOLE: RecordingType = RecordingType("Kanban::Wormhole")

        /** "Message" */
        val MESSAGE: RecordingType = RecordingType("Message")

        /** "Message::Board" */
        val MESSAGE_BOARD: RecordingType = RecordingType("Message::Board")

        /** "Notebook::Note" */
        val NOTEBOOK_NOTE: RecordingType = RecordingType("Notebook::Note")

        /** "Printout" */
        val PRINTOUT: RecordingType = RecordingType("Printout")

        /** "Questionnaire" */
        val QUESTIONNAIRE: RecordingType = RecordingType("Questionnaire")

        /** "Question" */
        val QUESTION: RecordingType = RecordingType("Question")

        /** "Question::Answer" */
        val QUESTION_ANSWER: RecordingType = RecordingType("Question::Answer")

        /** "Relay" */
        val RELAY: RecordingType = RecordingType("Relay")

        /** "Schedule" */
        val SCHEDULE: RecordingType = RecordingType("Schedule")

        /** "Schedule::Entry" */
        val SCHEDULE_ENTRY: RecordingType = RecordingType("Schedule::Entry")

        /** "Schedule::Entry::Occurrence" */
        val SCHEDULE_ENTRY_OCCURRENCE: RecordingType = RecordingType("Schedule::Entry::Occurrence")

        /** "Timeline" */
        val TIMELINE: RecordingType = RecordingType("Timeline")

        /** "Timesheet" */
        val TIMESHEET: RecordingType = RecordingType("Timesheet")

        /** "Timesheet::Entry" */
        val TIMESHEET_ENTRY: RecordingType = RecordingType("Timesheet::Entry")

        /** "Todoset" */
        val TODOSET: RecordingType = RecordingType("Todoset")

        /** "Todolist" */
        val TODOLIST: RecordingType = RecordingType("Todolist")

        /** "Todo" */
        val TODO: RecordingType = RecordingType("Todo")

        /** "Upload" */
        val UPLOAD: RecordingType = RecordingType("Upload")

        /** "Vault" */
        val VAULT: RecordingType = RecordingType("Vault")

        /** Every value this SDK version knows, in spec order. */
        val entries: List<RecordingType> = listOf(
            ATTACHMENT,
            AUTOLINKED_IMAGE,
            CHAT_TRANSCRIPT,
            CHAT_LINES_CODE,
            CHAT_LINES_INTEGRATION,
            CHAT_LINES_MEMBERSHIP_CHANGE,
            CHAT_LINES_PLAY,
            CHAT_LINES_REIMAGING,
            CHAT_LINES_RENAMING,
            CHAT_LINES_RICH_TEXT,
            CHAT_LINES_TEXT,
            CHAT_LINES_UPLOAD,
            CLIENT_BOARD,
            CLIENT_INTRODUCTION,
            CLIENT_CORRESPONDENCE,
            CLIENT_FORWARD,
            CLIENT_REPLY,
            CLIENT_APPROVAL,
            CLIENT_APPROVAL_RESPONSE,
            CLOUD_FILE,
            COMMENT,
            DOCK,
            DOCUMENT,
            DOOR,
            EMBED,
            GALLERY,
            GAUGE,
            GAUGE_NEEDLE,
            GOOGLE_DOCUMENT,
            HILL_DOT,
            HILL_VERSION,
            INBOX,
            INBOX_FORWARD,
            INBOX_REPLY,
            JOURNAL,
            JOURNAL_ENTRY,
            KANBAN_BOARDSET,
            KANBAN_BOARD,
            KANBAN_CARD,
            KANBAN_COLUMN,
            KANBAN_DONE_COLUMN,
            KANBAN_NOT_NOW_COLUMN,
            KANBAN_ON_HOLD,
            KANBAN_STEP,
            KANBAN_TRIAGE,
            KANBAN_WORMHOLE,
            MESSAGE,
            MESSAGE_BOARD,
            NOTEBOOK_NOTE,
            PRINTOUT,
            QUESTIONNAIRE,
            QUESTION,
            QUESTION_ANSWER,
            RELAY,
            SCHEDULE,
            SCHEDULE_ENTRY,
            SCHEDULE_ENTRY_OCCURRENCE,
            TIMELINE,
            TIMESHEET,
            TIMESHEET_ENTRY,
            TODOSET,
            TODOLIST,
            TODO,
            UPLOAD,
            VAULT
        )
    }
}
