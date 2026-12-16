@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.FlexibleTime
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * SearchResult entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class SearchResult(
    val content: String?,
    val description: String?,
    val id: Long? = null,
    val status: String? = null,
    @SerialName("visible_to_clients") val visibleToClients: Boolean? = null,
    @SerialName("created_at") val createdAt: Instant? = null,
    @SerialName("updated_at") val updatedAt: Instant? = null,
    val title: String? = null,
    @SerialName("inherits_status") val inheritsStatus: Boolean? = null,
    val type: String? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("bubble_up_url") val bubbleUpUrl: String? = null,
    val parent: RecordingParent? = null,
    val bucket: RecordingBucket? = null,
    val creator: Person? = null,
    @SerialName("plain_text_content") val plainTextContent: String? = null,
    @SerialName("plain_text_description") val plainTextDescription: String? = null,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>? = null,
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>? = null,
    val attachments: List<SearchResultAttachment>? = null,
    val subject: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    val language: String? = null,
    @SerialName("image_url") val imageUrl: String? = null,
    @SerialName("sound_url") val soundUrl: String? = null,
    @SerialName("original_id") val originalId: Long? = null,
    val original: CampfireLineOriginal? = null,
    val subscribers: List<Person>? = null,
    val color: String? = null,
    @SerialName("cards_count") val cardsCount: Int? = null,
    @SerialName("archived_cards_count") val archivedCardsCount: Int? = null,
    @SerialName("comment_count") val commentCount: Int? = null,
    @SerialName("cards_url") val cardsUrl: String? = null,
    @SerialName("on_hold") val onHold: CardColumnOnHold? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    val position: Int? = null,
    val filename: String? = null,
    @SerialName("content_type") val contentType: String? = null,
    @SerialName("byte_size") val byteSize: Long? = null,
    val previewable: Boolean? = null,
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    @SerialName("preview_url") val previewUrl: String? = null,
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null,
    @SerialName("download_url") val downloadUrl: String? = null,
    @SerialName("app_download_url") val appDownloadUrl: String? = null,
    val completed: Boolean? = null,
    @SerialName("all_day") val allDay: Boolean? = null,
    @SerialName("starts_at") val startsAt: FlexibleTime? = null,
    @SerialName("ends_at") val endsAt: FlexibleTime? = null,
    @SerialName("documents_count") val documentsCount: Int? = null,
    @SerialName("uploads_count") val uploadsCount: Int? = null,
    @SerialName("vaults_count") val vaultsCount: Int? = null,
    val summary: String? = null,
    val name: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }

    /** [bubbleUpUrl] as a typed [BubbleUpLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bubbleUpLink: BubbleUpLink? get() = bubbleUpUrl?.let { BubbleUpLink(it) }
}
