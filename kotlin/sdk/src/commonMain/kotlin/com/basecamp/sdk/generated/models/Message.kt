@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * Message entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Message(
    val id: Long,
    val status: RecordingStatus,
    @SerialName("visible_to_clients") val visibleToClients: Boolean,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /** Same as `subject`. */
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
    val parent: RecordingParent,
    val bucket: TodoBucket,
    val creator: Person,
    val subject: String,
    /** The body of the message, as HTML. */
    val content: String,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    val category: RecordingCategory? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /**
     * Identifies the message's current subject and content: it changes when
     * either is edited, and not for a comment, boost, pin, or a change of
     * subscribers, status or category. Send it back with an update to have
     * Basecamp refuse the update if someone edited the message in between
     * (BC3 #15108). Opaque: compare for equality only.
     */
    @SerialName("content_version") val contentVersion: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
