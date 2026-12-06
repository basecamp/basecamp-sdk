@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Todolist entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Todolist(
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
    @SerialName("bubble_up_url") val bubbleUpUrl: String,
    val parent: TodoParent,
    val bucket: TodoBucket,
    val creator: Person,
    val description: String,
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>,
    val name: String,
    val color: String?,
    @SerialName("comments_app_url") val commentsAppUrl: String,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    val position: Int? = null,
    val completed: Boolean? = null,
    @SerialName("completed_ratio") val completedRatio: String? = null,
    @SerialName("todos_url") val todosUrl: String? = null,
    @SerialName("groups_url") val groupsUrl: String? = null,
    @SerialName("group_position_url") val groupPositionUrl: String? = null,
    @SerialName("plain_text_description") val plainTextDescription: String? = null,
    @SerialName("remaining_todos") val remainingTodos: List<Todo>? = null,
    val groups: List<Todolist>? = null,
    @SerialName("recently_completed_todos") val recentlyCompletedTodos: List<Todo>? = null,
    @SerialName("app_todos_url") val appTodosUrl: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    @SerialName("can_move") val canMove: Boolean? = null,
    @SerialName("can_archive_or_trash") val canArchiveOrTrash: Boolean? = null,
    @SerialName("can_share_publicly") val canSharePublicly: Boolean? = null,
    @SerialName("archived_todos_count") val archivedTodosCount: Int? = null,
    @SerialName("archived_groups_count") val archivedGroupsCount: Int? = null
) {
    /** [bubbleUpUrl] as a typed [BubbleUpLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bubbleUpLink: BubbleUpLink get() = BubbleUpLink(bubbleUpUrl)

    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
