package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * The uploaded attachment. Only `attachable_sgid` is sure to be sent: Basecamp
 * sent nothing else from the API host before BC3 #15097, so the rest are
 * optional.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CreateAttachmentResponseContent(
    /** Signed global ID for embedding the file in rich text. */
    @SerialName("attachable_sgid") val attachableSgid: String? = null,
    /** The attachment's id. */
    val id: Long? = null,
    /**
     * Signed global ID for embedding the file in rich text. Same value as
     * `attachable_sgid`.
     */
    val sgid: String? = null,
    /** URL to poll for whether the preview is still being made. */
    @SerialName("status_url") val statusUrl: String? = null,
    /** The caption written under the file. Null on a new upload, which has none. */
    val caption: String? = null,
    /** Size of the file in bytes. */
    @SerialName("byte_size") val byteSize: Long? = null,
    @SerialName("content_type") val contentType: String? = null,
    /**
     * Pixel width. Null when Basecamp doesn't know it, and may be float-spelled
     * (`1024.0`); see `RichTextAttachment.width`.
     */
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    /** Pixel height. Null when Basecamp doesn't know it; see `width`. */
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    /**
     * Basecamp's storage key for the file, the one its preview and download URLs
     * are built from.
     */
    val key: String? = null,
    val filename: String? = null,
    /** URL of the uploaded file. */
    @SerialName("download_url") val downloadUrl: String? = null,
    /** Whether Basecamp shows the file as a preview image. */
    val previewable: Boolean? = null,
    /**
     * True while Basecamp is still making the preview, so the preview and
     * thumbnail URLs may not show the file yet. Absent otherwise.
     */
    @SerialName("processing_preview") val processingPreview: Boolean? = null,
    /** URL of a full-size preview image of the file. */
    @SerialName("preview_url") val previewUrl: String? = null,
    /** URL of a thumbnail image of the file, sized for a card. */
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null
)
