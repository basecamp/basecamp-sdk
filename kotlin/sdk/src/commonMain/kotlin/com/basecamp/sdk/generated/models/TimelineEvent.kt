@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * TimelineEvent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class TimelineEvent(
    val id: Long? = null,
    @SerialName("created_at") val createdAt: Instant? = null,
    /**
     * What kind of activity the event records. Open, non-exhaustive vocabulary —
     * BC3 documents "common values include" and adds new kinds over time, so
     * treat unrecognized values as valid. Common values include message_created,
     * comment_created, todo_created, todo_completed, upload_created,
     * document_created, google_document_created, schedule_entry_created,
     * schedule_entry_rescheduled, question_created, question_answer_created,
     * chat_transcript_rollup, kanban_card_created, kanban_card_completed,
     * inbox_forward_created, client_correspondence_created, dock_created, and
     * project_access_changed.
     */
    val kind: String? = null,
    @SerialName("parent_recording_id") val parentRecordingId: Long? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    val creator: Person? = null,
    val action: String? = null,
    val target: String? = null,
    val title: String? = null,
    @SerialName("summary_excerpt") val summaryExcerpt: String? = null,
    /**
     * Avatar URLs of participants — populated for chat_transcript_rollup events
     * (the people summarized in the rollup); an empty array otherwise.
     */
    @SerialName("avatars_sample") val avatarsSample: List<String>? = null,
    val bucket: TimelineBucket? = null,
    val data: TimelineEventData? = null,
    /**
     * Files attached to the event's recording, when it has any. Heterogeneous:
     * an upload-kind recording contributes its full Upload shape, while other
     * recordings contribute rich-text attachment/blob partials. Modeled as an
     * optional-field superset so a single element type decodes either variant;
     * consumers should treat the per-variant fields as present-or-absent.
     */
    val attachments: List<TimelineAttachment>? = null
)
