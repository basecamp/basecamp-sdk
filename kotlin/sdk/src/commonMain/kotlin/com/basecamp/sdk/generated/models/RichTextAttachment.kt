package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * Structured metadata for a downloadable file attachment embedded in a
 * rich text attribute. Every rich text attribute in an API response is
 * accompanied by a corresponding `*_attachments` array named after the
 * attribute (a Todo's `description_attachments` for its `description`).
 * Mentions, remote images, and opengraph embeds are excluded — only
 * downloadable file attachments appear.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class RichTextAttachment(
    val id: Long,
    val sgid: String,
    val filename: String,
    @SerialName("content_type") val contentType: String,
    @SerialName("byte_size") val byteSize: Long,
    @SerialName("download_url") val downloadUrl: String,
    val previewable: Boolean,
    @SerialName("preview_url") val previewUrl: String,
    @SerialName("thumbnail_url") val thumbnailUrl: String,
    /**
     * Pixel dimensions, present as keys on every attachment but null for
     * non-image blobs, and the BC3 API may serialize them float-spelled
     * (`1024.0`) — hence optional/nullable rather than `@required` (the enhance
     * pass marks them `nullable: true` in the OpenAPI). All SDKs decode both
     * forms faithfully and type the nullable value statically: Go `types.FlexInt`
     * → `*int32`, Kotlin `Int?` via `FlexibleIntSerializer`, Swift `Int32?`,
     * TypeScript `number | null`, Python `Optional[int | float]` (raw JSON keeps
     * the float), Ruby nilable. See SPEC.md §10 Type Fidelity.
     */
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    /** See `width` — same nullable/float-spelled behavior and cross-SDK note. */
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    /** The caption written under the file, null when it has none. */
    val caption: String? = null
)
