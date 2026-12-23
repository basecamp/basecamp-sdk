package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * A file on an upload line (`chats/lines/_upload.json.jbuilder`). A gallery is
 * one upload line with a file for each picture.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CampfireLineAttachment(
    val title: String? = null,
    /** A preview of the file, when `previewable`. */
    val url: String? = null,
    val filename: String? = null,
    @SerialName("content_type") val contentType: String? = null,
    @SerialName("byte_size") val byteSize: Long? = null,
    @SerialName("download_url") val downloadUrl: String? = null,
    /**
     * Pixel width. With `height`, the ratio to draw the preview at when the file
     * is `previewable`; the preview itself can be smaller. Null until the
     * preview is made and for a file without dimensions, and may be
     * float-spelled (`1024.0`), see `RichTextAttachment.width` (BC3 #14763).
     */
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    /** See `width`. */
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    /** The file's storage key. */
    val key: String? = null,
    /** Whether `url`, `preview_url` and `thumbnail_url` show a preview. */
    val previewable: Boolean? = null,
    /** Full-size preview URL. */
    @SerialName("preview_url") val previewUrl: String? = null,
    /** Thumbnail URL. */
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null,
    /**
     * True while the preview is still being made, and absent otherwise.
     * Processing can fail or take long, so don't wait for it indefinitely.
     */
    @SerialName("processing_preview") val processingPreview: Boolean? = null
)
