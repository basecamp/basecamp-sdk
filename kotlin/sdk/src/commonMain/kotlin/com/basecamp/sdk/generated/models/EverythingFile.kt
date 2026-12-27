@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * A single item in the /files.json feed. An optional-field superset over three
 * wire variants — a full Upload recording, a Basecamp Document recording, and a
 * rich-text attachment wrapped in a recording envelope (distinguished by
 * `attachable_sgid` and blob metadata). Every field is optional; a given
 * instance populates only the fields of the variant it represents. Unknown
 * fields are ignored by every SDK decoder, so the superset need not enumerate
 * every field of the Upload/Document recordings.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class EverythingFile(
    /** Recording (Upload/Document) or attachment id. */
    val id: Long? = null,
    val status: RecordingStatus? = null,
    @SerialName("visible_to_clients") val visibleToClients: Boolean? = null,
    @SerialName("created_at") val createdAt: Instant? = null,
    @SerialName("updated_at") val updatedAt: Instant? = null,
    val title: String? = null,
    @SerialName("inherits_status") val inheritsStatus: Boolean? = null,
    /** "Upload", "Document", or "Attachment". */
    val type: String? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("bookmark_url") val bookmarkUrl: String? = null,
    @SerialName("subscription_url") val subscriptionUrl: String? = null,
    @SerialName("comments_count") val commentsCount: Int? = null,
    @SerialName("comments_url") val commentsUrl: String? = null,
    @SerialName("boosts_count") val boostsCount: Int? = null,
    @SerialName("boosts_url") val boostsUrl: String? = null,
    val position: Int? = null,
    val parent: RecordingParent? = null,
    val bucket: RecordingBucket? = null,
    val creator: Person? = null,
    /**
     * Present on the rich-text attachment variant: signed global id of the
     * attachment (uploads/documents omit it).
     */
    @SerialName("attachable_sgid") val attachableSgid: String? = null,
    @SerialName("content_type") val contentType: String? = null,
    @SerialName("byte_size") val byteSize: Long? = null,
    val filename: String? = null,
    @SerialName("download_url") val downloadUrl: String? = null,
    @SerialName("app_download_url") val appDownloadUrl: String? = null,
    /** Pixel width; null for non-image blobs and may be float-spelled (1024.0). */
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    /** Pixel height; null for non-image blobs and may be float-spelled (1024.0). */
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    /**
     * Whether Basecamp can draw a preview of the file. Attachment variant only;
     * uploads and documents omit it.
     */
    val previewable: Boolean? = null,
    /** URL of a full-size preview image of the file (attachment variant only). */
    @SerialName("preview_url") val previewUrl: String? = null,
    /**
     * URL of a thumbnail image of the file, sized for a card (attachment variant
     * only).
     */
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null,
    /** Rich-text description (upload/document variants). */
    val description: String? = null,
    @SerialName("description_attachments") val descriptionAttachments: List<RichTextAttachment>? = null,
    /** Rich-text body of the Document variant (uploads/attachments omit it). */
    val content: String? = null,
    @SerialName("content_attachments") val contentAttachments: List<RichTextAttachment>? = null,
    /**
     * Color label in Docs & Files, on the Upload and Document variants: white,
     * red, orange, yellow, green, blue, aqua, purple, gray, pink or brown. Null
     * and white both mean no label (BC3 #14775). Attachments omit it.
     */
    val color: String? = null,
    /** Present on a document (BC3 #15108): see `Document.content_version`. */
    @SerialName("content_version") val contentVersion: String? = null
) {
    /** [bookmarkUrl] as a typed [BookmarkLink] (SPEC.md §24), for the `…ByLink` methods. */
    val bookmarkLink: BookmarkLink? get() = bookmarkUrl?.let { BookmarkLink(it) }

    /** [subscriptionUrl] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink? get() = subscriptionUrl?.let { SubscriptionLink(it) }
}
