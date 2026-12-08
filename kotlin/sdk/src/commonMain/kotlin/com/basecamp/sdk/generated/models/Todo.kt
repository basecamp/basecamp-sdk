@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * Todo entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Todo(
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
    val parent: TodoParent,
    val bucket: TodoBucket,
    val creator: Person,
    val content: String,
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    val position: Int? = null,
    val description: String? = null,
    val completed: Boolean? = null,
    val completion: RecordingCompletion? = null,
    @SerialName("starts_on") val startsOn: CalendarDate? = null,
    @SerialName("due_on") val dueOn: CalendarDate? = null,
    val assignees: List<Person>? = null,
    @SerialName("completion_subscribers") val completionSubscribers: List<Person>? = null,
    @SerialName("completion_url") val completionUrl: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    @SerialName("repetition_schedule") val repetitionSchedule: RecurrenceSchedule? = null,
    @SerialName("subtasks_count") val subtasksCount: Int? = null,
    @SerialName("subtasks_completed_count") val subtasksCompletedCount: Int? = null,
    @SerialName("subtasks_url") val subtasksUrl: String? = null,
    val steps: List<Subtask>? = null,
    @SerialName("can_move") val canMove: Boolean? = null,
    @SerialName("can_archive_or_trash") val canArchiveOrTrash: Boolean? = null,
    @SerialName("can_share_publicly") val canSharePublicly: Boolean? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }

    /** [completionUrl] as a typed [TodoCompletionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val todoCompletionLink: TodoCompletionLink? get() = completionUrl?.let { TodoCompletionLink(it) }
}
