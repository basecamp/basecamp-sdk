package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A previewable file in a notification's content: an image, or a video or
 * document Basecamp can draw a thumbnail for. A notification carries at most
 * the first 10.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PreviewableAttachment(
    /** The attachment's id. */
    val id: Long? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp; read download_url for the file, or preview_url for an image of it")
    val url: String? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp; read the notification's app_url instead")
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("content_type") val contentType: String? = null,
    val filename: String? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp; read byte_size instead")
    val filesize: Long? = null,
    /** Pixel width of the original. Basecamp sends null when it doesn't know it. */
    val width: Int? = null,
    /** Pixel height of the original. Basecamp sends null when it doesn't know it. */
    val height: Int? = null,
    /** The caption written under the file. Null when it has none. */
    val caption: String? = null,
    /** Size of the file in bytes. */
    @SerialName("byte_size") val byteSize: Long? = null,
    /** URL of the original file. */
    @SerialName("download_url") val downloadUrl: String? = null,
    /** URL of a full-size preview image of the file. */
    @SerialName("preview_url") val previewUrl: String? = null,
    /** URL of a thumbnail image of the file, sized for a card. */
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null,
    /**
     * Whether Basecamp can draw a preview of the file. Always true here, since a
     * notification lists only previewable attachments.
     */
    val previewable: Boolean? = null,
    /**
     * True while Basecamp is still making the preview, so the preview and
     * thumbnail URLs may not show the file yet. Absent otherwise.
     */
    @SerialName("processing_preview") val processingPreview: Boolean? = null,
    /** Signed global ID for embedding the file in rich text. Same value as `sgid`. */
    @SerialName("attachable_sgid") val attachableSgid: String? = null,
    /** Signed global ID for embedding the file in rich text. */
    val sgid: String? = null,
    /**
     * URL to poll just after an upload for whether the preview is still being
     * made. Basecamp answers it with 403 once the file is in use, as one in a
     * notification is.
     */
    @SerialName("status_url") val statusUrl: String? = null,
    /**
     * Basecamp's storage key for the file, the one its preview and download URLs
     * are built from.
     */
    val key: String? = null
)
