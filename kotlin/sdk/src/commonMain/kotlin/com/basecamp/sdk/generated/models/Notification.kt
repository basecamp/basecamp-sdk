@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Notification entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Notification(
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /**
     * The notification category: `inbox`, `chats`, `pings`, `bubbles`,
     * or `mentions`.
     */
    val section: String? = null,
    @SerialName("unread_count") val unreadCount: Int? = null,
    @SerialName("unread_at") val unreadAt: Instant? = null,
    @SerialName("read_at") val readAt: Instant? = null,
    @SerialName("readable_sgid") val readableSgid: String? = null,
    @SerialName("readable_identifier") val readableIdentifier: String? = null,
    val title: String? = null,
    val type: String? = null,
    /**
     * The icon a client shows for the item, finer-grained than `type`:
     * `todo_added`, `todo_scheduled`, `kanban` or `subtask` for to-do,
     * card and step events, and otherwise the readable's type in snake case
     * (`recording`, `event`, …) (`My::ReadingsHelper#readable_icon_type`).
     * Open-ended, so match the values you draw and fall back for the rest.
     * Absent on BC4.
     */
    @SerialName("icon_type") val iconType: String? = null,
    @SerialName("bucket_name") val bucketName: String? = null,
    val creator: Person? = null,
    @SerialName("content_excerpt") val contentExcerpt: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("unread_url") val unreadUrl: String? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("memory_url") val memoryUrl: String? = null,
    /**
     * URL for the Bubble Up record covering this notification (BC5 addition).
     * Eligibility-gated — only present on items the current user can bubble up.
     */
    @SerialName("bubble_up_url") val bubbleUpUrl: String? = null,
    /**
     * Scheduled resurfacing time when this item is queued as a scheduled
     * Bubble Up (BC5 addition). Absent when there is no scheduled time.
     */
    @SerialName("bubble_up_at") val bubbleUpAt: Instant? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    val subscribed: Boolean? = null,
    @SerialName("previewable_attachments") val previewableAttachments: List<PreviewableAttachment>? = null,
    /** Present on ping notifications */
    val participants: List<Person>? = null,
    /** Whether the ping has a custom name (pings only) */
    val named: Boolean? = null,
    /** Custom image URL (pings only) */
    @SerialName("image_url") val imageUrl: String? = null,
    /**
     * The one image that stands for the ping (pings only): its custom image
     * when one is set, the other person's avatar in a one-on-one, and
     * otherwise the first four other people tiled into a circle, with a count
     * of everyone when there are more. Absent on BC4.
     */
    @SerialName("avatar_url") val avatarUrl: String? = null,
    /**
     * The web address a link announcement points to, usually outside Basecamp;
     * present only when the item is a link announcement.
     */
    @SerialName("external_url") val externalUrl: String? = null
) {
    /** [unreadUrl] as a typed [UnreadLink] (SPEC.md §24), for the `…ByLink` methods. */
    val unreadLink: UnreadLink? get() = unreadUrl?.let { UnreadLink(it) }

    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [bubbleUpUrl] as a typed [BubbleUpLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bubbleUpLink: BubbleUpLink? get() = bubbleUpUrl?.let { BubbleUpLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
