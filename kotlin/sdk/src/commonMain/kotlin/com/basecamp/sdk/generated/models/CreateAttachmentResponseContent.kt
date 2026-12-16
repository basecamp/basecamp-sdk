package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import com.basecamp.sdk.serialization.FlexibleIntSerializer

/**
 * The body of a CreateAttachment response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CreateAttachmentResponseContent(
    @SerialName("attachable_sgid") val attachableSgid: String? = null,
    val id: Long? = null,
    val sgid: String? = null,
    @SerialName("status_url") val statusUrl: String? = null,
    val caption: String? = null,
    @SerialName("byte_size") val byteSize: Long? = null,
    @SerialName("content_type") val contentType: String? = null,
    @Serializable(with = FlexibleIntSerializer::class)
    val width: Int? = null,
    @Serializable(with = FlexibleIntSerializer::class)
    val height: Int? = null,
    val key: String? = null,
    val filename: String? = null,
    @SerialName("download_url") val downloadUrl: String? = null,
    val previewable: Boolean? = null,
    @SerialName("processing_preview") val processingPreview: Boolean? = null,
    @SerialName("preview_url") val previewUrl: String? = null,
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null
)
