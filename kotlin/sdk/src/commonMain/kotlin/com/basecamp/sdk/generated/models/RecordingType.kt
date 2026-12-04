package com.basecamp.sdk.generated.models

import kotlin.jvm.JvmField
import kotlin.jvm.JvmStatic
import kotlinx.serialization.KSerializer
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.SerialDescriptor
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder

/**
 * A recording's recordable type, as BC3 spells it (`recording.recordable_type`).
 * Values from bc3 app/models/concerns/recordable.rb (`Recordable::CORE_TYPES`);
 * `Recordable::TYPES` adds any configured `extra_types`, which is one more
 * reason the set is open.
 * Open: Basecamp can add a value. A value this SDK does not list still decodes,
 * keeps its exact string, and is sent back unchanged.
 *
 * An open enum: the wire value is kept as [value], so a value this SDK
 * version does not know decodes without failing and re-encodes unchanged.
 * The known values are the companion constants, listed in [entries]; test
 * with == (or when, with an else branch), and [isKnown] says whether the
 * value is one of them. `RecordingType("x")` (Kotlin) or `RecordingType.of("x")`
 * (Java) gives the constant for a known value and keeps any other string,
 * to send a value the SDK does not list yet.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable(with = RecordingType.Serializer::class)
class RecordingType private constructor(val value: String) {
    /** Whether [value] is one of the values this SDK version knows ([entries]). */
    val isKnown: Boolean get() = this in entries

    override fun equals(other: Any?): Boolean = other is RecordingType && other.value == value

    override fun hashCode(): Int = value.hashCode()

    /** The raw wire value. */
    override fun toString(): String = value

    companion object {
        /** "Attachment" */
        @JvmField
        val ATTACHMENT: RecordingType = RecordingType("Attachment")

        /** "AutolinkedImage" */
        @JvmField
        val AUTOLINKED_IMAGE: RecordingType = RecordingType("AutolinkedImage")

        /** "Chat::Transcript" */
        @JvmField
        val CHAT_TRANSCRIPT: RecordingType = RecordingType("Chat::Transcript")

        /** "Chat::Lines::Code" */
        @JvmField
        val CHAT_LINES_CODE: RecordingType = RecordingType("Chat::Lines::Code")

        /** "Chat::Lines::Integration" */
        @JvmField
        val CHAT_LINES_INTEGRATION: RecordingType = RecordingType("Chat::Lines::Integration")

        /** "Chat::Lines::MembershipChange" */
        @JvmField
        val CHAT_LINES_MEMBERSHIP_CHANGE: RecordingType = RecordingType("Chat::Lines::MembershipChange")

        /** "Chat::Lines::Play" */
        @JvmField
        val CHAT_LINES_PLAY: RecordingType = RecordingType("Chat::Lines::Play")

        /** "Chat::Lines::Reimaging" */
        @JvmField
        val CHAT_LINES_REIMAGING: RecordingType = RecordingType("Chat::Lines::Reimaging")

        /** "Chat::Lines::Renaming" */
        @JvmField
        val CHAT_LINES_RENAMING: RecordingType = RecordingType("Chat::Lines::Renaming")

        /** "Chat::Lines::RichText" */
        @JvmField
        val CHAT_LINES_RICH_TEXT: RecordingType = RecordingType("Chat::Lines::RichText")

        /** "Chat::Lines::Text" */
        @JvmField
        val CHAT_LINES_TEXT: RecordingType = RecordingType("Chat::Lines::Text")

        /** "Chat::Lines::Upload" */
        @JvmField
        val CHAT_LINES_UPLOAD: RecordingType = RecordingType("Chat::Lines::Upload")

        /** "Client::Board" */
        @JvmField
        val CLIENT_BOARD: RecordingType = RecordingType("Client::Board")

        /** "Client::Introduction" */
        @JvmField
        val CLIENT_INTRODUCTION: RecordingType = RecordingType("Client::Introduction")

        /** "Client::Correspondence" */
        @JvmField
        val CLIENT_CORRESPONDENCE: RecordingType = RecordingType("Client::Correspondence")

        /** "Client::Forward" */
        @JvmField
        val CLIENT_FORWARD: RecordingType = RecordingType("Client::Forward")

        /** "Client::Reply" */
        @JvmField
        val CLIENT_REPLY: RecordingType = RecordingType("Client::Reply")

        /** "Client::Approval" */
        @JvmField
        val CLIENT_APPROVAL: RecordingType = RecordingType("Client::Approval")

        /** "Client::Approval::Response" */
        @JvmField
        val CLIENT_APPROVAL_RESPONSE: RecordingType = RecordingType("Client::Approval::Response")

        /** "CloudFile" */
        @JvmField
        val CLOUD_FILE: RecordingType = RecordingType("CloudFile")

        /** "Comment" */
        @JvmField
        val COMMENT: RecordingType = RecordingType("Comment")

        /** "Dock" */
        @JvmField
        val DOCK: RecordingType = RecordingType("Dock")

        /** "Document" */
        @JvmField
        val DOCUMENT: RecordingType = RecordingType("Document")

        /** "Door" */
        @JvmField
        val DOOR: RecordingType = RecordingType("Door")

        /** "Embed" */
        @JvmField
        val EMBED: RecordingType = RecordingType("Embed")

        /** "Gallery" */
        @JvmField
        val GALLERY: RecordingType = RecordingType("Gallery")

        /** "Gauge" */
        @JvmField
        val GAUGE: RecordingType = RecordingType("Gauge")

        /** "Gauge::Needle" */
        @JvmField
        val GAUGE_NEEDLE: RecordingType = RecordingType("Gauge::Needle")

        /** "GoogleDocument" */
        @JvmField
        val GOOGLE_DOCUMENT: RecordingType = RecordingType("GoogleDocument")

        /** "Hill::Dot" */
        @JvmField
        val HILL_DOT: RecordingType = RecordingType("Hill::Dot")

        /** "Hill::Version" */
        @JvmField
        val HILL_VERSION: RecordingType = RecordingType("Hill::Version")

        /** "Inbox" */
        @JvmField
        val INBOX: RecordingType = RecordingType("Inbox")

        /** "Inbox::Forward" */
        @JvmField
        val INBOX_FORWARD: RecordingType = RecordingType("Inbox::Forward")

        /** "Inbox::Reply" */
        @JvmField
        val INBOX_REPLY: RecordingType = RecordingType("Inbox::Reply")

        /** "Journal" */
        @JvmField
        val JOURNAL: RecordingType = RecordingType("Journal")

        /** "Journal::Entry" */
        @JvmField
        val JOURNAL_ENTRY: RecordingType = RecordingType("Journal::Entry")

        /** "Kanban::Boardset" */
        @JvmField
        val KANBAN_BOARDSET: RecordingType = RecordingType("Kanban::Boardset")

        /** "Kanban::Board" */
        @JvmField
        val KANBAN_BOARD: RecordingType = RecordingType("Kanban::Board")

        /** "Kanban::Card" */
        @JvmField
        val KANBAN_CARD: RecordingType = RecordingType("Kanban::Card")

        /** "Kanban::Column" */
        @JvmField
        val KANBAN_COLUMN: RecordingType = RecordingType("Kanban::Column")

        /** "Kanban::DoneColumn" */
        @JvmField
        val KANBAN_DONE_COLUMN: RecordingType = RecordingType("Kanban::DoneColumn")

        /** "Kanban::NotNowColumn" */
        @JvmField
        val KANBAN_NOT_NOW_COLUMN: RecordingType = RecordingType("Kanban::NotNowColumn")

        /** "Kanban::OnHold" */
        @JvmField
        val KANBAN_ON_HOLD: RecordingType = RecordingType("Kanban::OnHold")

        /** "Kanban::Step" */
        @JvmField
        val KANBAN_STEP: RecordingType = RecordingType("Kanban::Step")

        /** "Kanban::Triage" */
        @JvmField
        val KANBAN_TRIAGE: RecordingType = RecordingType("Kanban::Triage")

        /** "Kanban::Wormhole" */
        @JvmField
        val KANBAN_WORMHOLE: RecordingType = RecordingType("Kanban::Wormhole")

        /** "Message" */
        @JvmField
        val MESSAGE: RecordingType = RecordingType("Message")

        /** "Message::Board" */
        @JvmField
        val MESSAGE_BOARD: RecordingType = RecordingType("Message::Board")

        /** "Notebook::Note" */
        @JvmField
        val NOTEBOOK_NOTE: RecordingType = RecordingType("Notebook::Note")

        /** "Printout" */
        @JvmField
        val PRINTOUT: RecordingType = RecordingType("Printout")

        /** "Questionnaire" */
        @JvmField
        val QUESTIONNAIRE: RecordingType = RecordingType("Questionnaire")

        /** "Question" */
        @JvmField
        val QUESTION: RecordingType = RecordingType("Question")

        /** "Question::Answer" */
        @JvmField
        val QUESTION_ANSWER: RecordingType = RecordingType("Question::Answer")

        /** "Relay" */
        @JvmField
        val RELAY: RecordingType = RecordingType("Relay")

        /** "Schedule" */
        @JvmField
        val SCHEDULE: RecordingType = RecordingType("Schedule")

        /** "Schedule::Entry" */
        @JvmField
        val SCHEDULE_ENTRY: RecordingType = RecordingType("Schedule::Entry")

        /** "Schedule::Entry::Occurrence" */
        @JvmField
        val SCHEDULE_ENTRY_OCCURRENCE: RecordingType = RecordingType("Schedule::Entry::Occurrence")

        /** "Timeline" */
        @JvmField
        val TIMELINE: RecordingType = RecordingType("Timeline")

        /** "Timesheet" */
        @JvmField
        val TIMESHEET: RecordingType = RecordingType("Timesheet")

        /** "Timesheet::Entry" */
        @JvmField
        val TIMESHEET_ENTRY: RecordingType = RecordingType("Timesheet::Entry")

        /** "Todoset" */
        @JvmField
        val TODOSET: RecordingType = RecordingType("Todoset")

        /** "Todolist" */
        @JvmField
        val TODOLIST: RecordingType = RecordingType("Todolist")

        /** "Todo" */
        @JvmField
        val TODO: RecordingType = RecordingType("Todo")

        /** "Upload" */
        @JvmField
        val UPLOAD: RecordingType = RecordingType("Upload")

        /** "Vault" */
        @JvmField
        val VAULT: RecordingType = RecordingType("Vault")

        /** Every value this SDK version knows, in spec order. */
        @JvmField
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

        /** The constant for a known [value], or [value] kept as an unknown one. */
        @JvmStatic
        fun of(value: String): RecordingType = entries.firstOrNull { it.value == value } ?: RecordingType(value)

        /** Kotlin spelling of [of]: `RecordingType("x")`. */
        operator fun invoke(value: String): RecordingType = of(value)
    }

    /** Serializes as the raw string; decodes through [of], so nothing fails. */
    object Serializer : KSerializer<RecordingType> {
        override val descriptor: SerialDescriptor =
            PrimitiveSerialDescriptor("com.basecamp.sdk.generated.models.RecordingType", PrimitiveKind.STRING)

        override fun serialize(encoder: Encoder, value: RecordingType) = encoder.encodeString(value.value)

        override fun deserialize(decoder: Decoder): RecordingType = of(decoder.decodeString())
    }
}
