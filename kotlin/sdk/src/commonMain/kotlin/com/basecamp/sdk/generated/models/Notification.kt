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
    val section: String? = null,
    @SerialName("unread_count") val unreadCount: Int? = null,
    @SerialName("unread_at") val unreadAt: Instant? = null,
    @SerialName("read_at") val readAt: Instant? = null,
    @SerialName("readable_sgid") val readableSgid: String? = null,
    @SerialName("readable_identifier") val readableIdentifier: String? = null,
    val title: String? = null,
    val type: String? = null,
    @SerialName("icon_type") val iconType: String? = null,
    @SerialName("bucket_name") val bucketName: String? = null,
    val creator: Person? = null,
    @SerialName("content_excerpt") val contentExcerpt: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("unread_url") val unreadUrl: String? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("memory_url") val memoryUrl: String? = null,
    @SerialName("bubble_up_url") val bubbleUpUrl: String? = null,
    @SerialName("bubble_up_at") val bubbleUpAt: Instant? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    val subscribed: Boolean? = null,
    @SerialName("previewable_attachments") val previewableAttachments: List<PreviewableAttachment>? = null,
    val participants: List<Person>? = null,
    val named: Boolean? = null,
    @SerialName("image_url") val imageUrl: String? = null,
    @SerialName("avatar_url") val avatarUrl: String? = null,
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
