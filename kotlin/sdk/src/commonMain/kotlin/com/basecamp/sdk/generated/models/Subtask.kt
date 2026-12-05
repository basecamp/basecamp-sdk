@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * Subtask entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Subtask(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val parent: RecordingParent,
    val bucket: TodoBucket,
    val creator: Person,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    val position: Int? = null,
    @SerialName("due_on") val dueOn: CalendarDate? = null,
    val completed: Boolean? = null,
    val completion: RecordingCompletion? = null,
    @Deprecated("This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.created_at instead")
    @SerialName("completed_at") val completedAt: Instant? = null,
    @Deprecated("This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.creator instead")
    val completer: Person? = null,
    val assignees: List<Person>? = null,
    @SerialName("completion_url") val completionUrl: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [completionUrl] as a typed [SubtaskCompletionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subtaskCompletionLink: SubtaskCompletionLink? get() = completionUrl?.let { SubtaskCompletionLink(it) }
}
