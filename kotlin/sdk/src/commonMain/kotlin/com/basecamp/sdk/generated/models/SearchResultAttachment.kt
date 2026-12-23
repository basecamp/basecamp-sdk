package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * A file attached to a search result, in either of two wire shapes.
 *
 * This is an optional-field superset over the two variants the search
 * projection emits (the TimelineAttachment approach): the rich-text
 * attachment/blob shape rendered through `attachments/_attachment` +
 * `blobs/_blob` — the same emitters `RichTextAttachment` models — and the
 * aggregate a chat upload line builds inline in
 * `chats/lines/_upload.json.jbuilder`: a `title` and `url` over the same
 * `blobs/_blob` fields, since BC3 #14763. Only four keys are `@required`,
 * the ones both variants sent before that; `id`, `sgid` and `caption`
 * identify the rich-text variant, `title` and `url` the upload line.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class SearchResultAttachment(
    /** Original filename (both variants). */
    val filename: String,
    /** MIME type of the file (both variants). */
    @SerialName("content_type") val contentType: String,
    /** Size of the file in bytes (both variants). */
    @SerialName("byte_size") val byteSize: Long,
    /** Authenticated download URL for the file (both variants). */
    @SerialName("download_url") val downloadUrl: String,
    /** Attachment id (rich-text variant). */
    val id: Long? = null,
    /** Signed global id of the attachment (rich-text variant). */
    val sgid: String? = null,
    /** Whether the blob can be previewed (both variants). */
    val previewable: Boolean? = null,
    /** Full-size preview URL (both variants). */
    @SerialName("preview_url") val previewUrl: String? = null,
    /** Thumbnail URL (both variants). */
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null,
    /**
     * Pixel width (both variants) — null for non-image blobs and may be
     * float-spelled (`1024.0`); see `RichTextAttachment.width`.
     */
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    /** See `width` (both variants). */
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    /** Title of the attachment recording (chat upload-line variant). */
    val title: String? = null,
    /** Browser preview URL of the blob (chat upload-line variant). */
    val url: String? = null,
    /**
     * The caption its author gave the file, null without one (rich-text
     * variant).
     */
    val caption: String? = null
)
