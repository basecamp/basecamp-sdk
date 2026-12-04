@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * ClientCorrespondence entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ClientCorrespondence(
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
    val bucket: RecordingBucket,
    val creator: Person,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>,
    val subject: String,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    val content: String? = null,
    @SerialName("replies_count") val repliesCount: Int? = null,
    @SerialName("replies_url") val repliesUrl: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
