@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * Card entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Card(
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
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>,
    val parent: RecordingParent,
    val bucket: TodoBucket,
    val creator: Person,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    val position: Int? = null,
    val content: String? = null,
    val description: String? = null,
    @SerialName("due_on") val dueOn: CalendarDate? = null,
    val completed: Boolean? = null,
    val completion: RecordingCompletion? = null,
    @Deprecated("This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.created_at instead")
    @SerialName("completed_at") val completedAt: Instant? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    @SerialName("completion_url") val completionUrl: String? = null,
    @Deprecated("This shape is deprecated since 2026-10: Never sent by Basecamp; read completion.creator instead")
    val completer: Person? = null,
    val assignees: List<Person>? = null,
    @SerialName("completion_subscribers") val completionSubscribers: List<Person>? = null,
    /**
     * The first 100 subtasks, embedded read-only. A card with more than 100
     * reports the total in `subtasks_count`; fetch the rest from `subtasks_url`.
     */
    val steps: List<Subtask>? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /**
     * Subtask accounting (BC3 #12659). `subtasks_count` is the real total,
     * `subtasks_completed_count` how many are done, and `subtasks_url` the
     * paginated listing of all of them (`ListSubtasks`).
     */
    @SerialName("subtasks_count") val subtasksCount: Int? = null,
    @SerialName("subtasks_completed_count") val subtasksCompletedCount: Int? = null,
    @SerialName("subtasks_url") val subtasksUrl: String? = null,
    /**
     * Comment count of the card: the singular branch-partial key that
     * kanban/cards/_card.json.jbuilder emits beside the envelope's plural
     * `comments_count`. The same pair a gauge needle carries.
     */
    @SerialName("comment_count") val commentCount: Int? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
