@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * Recording entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Recording(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    val title: String,
    @SerialName("inherits_status") val inheritsStatus: Boolean,
    val type: RecordingType,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val bucket: RecordingBucket,
    val creator: Person,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("bubble_up_url") val bubbleUpUrl: String? = null,
    val content: String? = null,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>? = null,
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    @SerialName("subtasks_count") val subtasksCount: Int? = null,
    @SerialName("subtasks_completed_count") val subtasksCompletedCount: Int? = null,
    @SerialName("subtasks_url") val subtasksUrl: String? = null,
    val subject: String? = null,
    val category: RecordingCategory? = null,
    @SerialName("group_on") val groupOn: CalendarDate? = null,
    val from: String? = null,
    @SerialName("replies_count") val repliesCount: Int? = null,
    @SerialName("replies_url") val repliesUrl: String? = null,
    val position: Int? = null,
    val description: String? = null,
    val service: DoorService? = null,
    val parent: RecordingParent? = null,
    @SerialName("content_version") val contentVersion: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [bubbleUpUrl] as a typed [BubbleUpLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bubbleUpLink: BubbleUpLink? get() = bubbleUpUrl?.let { BubbleUpLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
