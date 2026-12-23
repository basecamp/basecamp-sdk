@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * A single timeline-event attachment. This is an optional-field superset over
 * two wire variants — a full Upload recording (upload-kind recordings, rendered
 * by BC3's uploads/_upload partial: the complete recording projection + rich-
 * text description + the upload body) and a rich-text attachment/blob partial
 * (all other recordings) — so one element type decodes either. Every field is
 * optional; a given instance populates only the fields of the variant it
 * represents. The upload-recording variant enumerates the full documented
 * projection so no documented field is silently dropped on decode.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class TimelineAttachment(
    /** Attachment or upload-recording id. */
    val id: Long? = null,
    /** MIME type of the file. */
    @SerialName("content_type") val contentType: String? = null,
    /** Size of the file in bytes. */
    @SerialName("byte_size") val byteSize: Long? = null,
    /** Original filename. */
    val filename: String? = null,
    /** Authenticated download URL for the file. */
    @SerialName("download_url") val downloadUrl: String? = null,
    /** Pixel width; null for non-image blobs and may be float-spelled (1024.0). */
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    /** Pixel height; null for non-image blobs and may be float-spelled (1024.0). */
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    /** Recording type, e.g. "Upload" (upload-recording variant). */
    val type: String? = null,
    /** Title of the upload recording. */
    val title: String? = null,
    /** Publication status of the upload recording (e.g. "active"). */
    val status: String? = null,
    /** Whether the recording inherits its status from its parent. */
    @SerialName("inherits_status") val inheritsStatus: Boolean? = null,
    /** When the upload recording was created. */
    @SerialName("created_at") val createdAt: Instant? = null,
    /** When the upload recording was last updated. */
    @SerialName("updated_at") val updatedAt: Instant? = null,
    /** API URL of the upload recording. */
    val url: String? = null,
    /** Web URL of the upload recording. */
    @SerialName("app_url") val appUrl: String? = null,
    /** Personal bookmark toggle URL for the current user. */
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    /** Subscription URL; present only when the recording is subscribable. */
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    /** Number of comments on the recording. */
    @SerialName("comments_count") val commentsCount: Int? = null,
    /** API URL for the recording's comments. */
    @SerialName("comments_url") val commentsUrl: String? = null,
    /** Number of boosts on the recording. */
    @SerialName("boosts_count") val boostsCount: Int? = null,
    /** API URL for the recording's boosts. */
    @SerialName("boosts_url") val boostsUrl: String? = null,
    /** Position within its parent; present only when the recording is positioned. */
    val position: Int? = null,
    val parent: RecordingParent? = null,
    val bucket: TodoBucket? = null,
    val creator: Person? = null,
    /** Rich-text description of the upload (HTML), when present. */
    val description: String? = null,
    /** Rich-text attachments referenced by the description. */
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>? = null,
    /** Web download URL (upload-recording variant). */
    @SerialName("app_download_url") val appDownloadUrl: String? = null,
    /** Whether the upload recording is visible to clients. */
    @SerialName("visible_to_clients") val visibleToClients: Boolean? = null,
    /** Signed global id of the attachable (attachment variant). */
    @SerialName("attachable_sgid") val attachableSgid: String? = null,
    /** Signed global id of the attachment (attachment variant). */
    val sgid: String? = null,
    /** URL to poll attachment processing status (attachment variant). */
    @SerialName("status_url") val statusUrl: String? = null,
    /** Caption text, if any (attachment variant). */
    val caption: String? = null,
    /** Storage key of the underlying blob (attachment variant). */
    val key: String? = null,
    /** Whether the blob can be previewed (attachment variant). */
    val previewable: Boolean? = null,
    /** Full-size preview URL (attachment variant). */
    @SerialName("preview_url") val previewUrl: String? = null,
    /** Thumbnail preview URL (attachment variant). */
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
