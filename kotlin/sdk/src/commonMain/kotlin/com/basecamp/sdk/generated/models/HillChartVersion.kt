@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A progress update on a hill chart: the note someone wrote when they
 * updated the chart, and where each tracked todolist sat at that moment.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class HillChartVersion(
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
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>,
    /**
     * Where each tracked todolist sat on the hill when the update was made,
     * ordered by position.
     */
    val dots: List<HillChartVersionDot>,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /** The note written with the update, as rich text. */
    val description: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
