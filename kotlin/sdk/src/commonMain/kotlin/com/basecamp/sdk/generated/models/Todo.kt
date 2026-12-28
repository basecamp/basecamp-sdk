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
    /** The to-do's text cut to 100 characters. `content` is all of it. */
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: String,
    /**
     * The record's address in the API: JSON, for the SDK. To open the record in
     * Basecamp or a browser, use `app_url`.
     */
    val url: String,
    /** The record's web address, to open in Basecamp or a browser. */
    @SerialName("app_url") val appUrl: String,
    val parent: TodoParent,
    val bucket: TodoBucket,
    val creator: Person,
    /**
     * The to-do's text, plain and in full. The notes under it are `description`,
     * which is HTML.
     */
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
    /**
     * Subtask accounting (BC3 #12659). `subtasks_count` is the real total,
     * `subtasks_completed_count` how many are done, and `subtasks_url` the
     * paginated listing of all of them (`ListSubtasks`).
     */
    @SerialName("subtasks_count") val subtasksCount: Int? = null,
    @SerialName("subtasks_completed_count") val subtasksCompletedCount: Int? = null,
    @SerialName("subtasks_url") val subtasksUrl: String? = null,
    /**
     * The first 100 subtasks, embedded read-only (BC5 addition). The shared
     * `subtasks/subtask` jbuilder partial emits the same `Subtask` shape a card
     * embeds. A to-do with more than 100 reports the total in
     * `subtasks_count`; fetch the rest from `subtasks_url`.
     */
    val steps: List<Subtask>? = null,
    /**
     * What the current user can do from this recording's menu in Basecamp
     * (BC3 #14599). Emitted only by the endpoints whose view asks for it
     * (`permissions: true`), such as this resource's own read. Absent
     * elsewhere, so absence means "not reported", not "no".
     * These answer for the user only, not for the recording's `status`.
     */
    @SerialName("can_move") val canMove: Boolean? = null,
    /** See `can_move`. */
    @SerialName("can_archive_or_trash") val canArchiveOrTrash: Boolean? = null,
    /** See `can_move`. */
    @SerialName("can_share_publicly") val canSharePublicly: Boolean? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }

    /** [completionUrl] as a typed [TodoCompletionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val todoCompletionLink: TodoCompletionLink? get() = completionUrl?.let { TodoCompletionLink(it) }
}
