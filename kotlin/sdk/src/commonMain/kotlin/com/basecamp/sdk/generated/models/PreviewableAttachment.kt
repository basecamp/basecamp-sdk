package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * PreviewableAttachment entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PreviewableAttachment(
    val id: Long? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp; read download_url for the file, or preview_url for an image of it")
    val url: String? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp; read the notification's app_url instead")
    @SerialName("app_url") val appUrl: String? = null,
    @SerialName("content_type") val contentType: String? = null,
    val filename: String? = null,
    @Deprecated("This shape is deprecated since 2026-12: Never sent by Basecamp; read byte_size instead")
    val filesize: Long? = null,
    val width: Int? = null,
    val height: Int? = null,
    val caption: String? = null,
    @SerialName("byte_size") val byteSize: Long? = null,
    @SerialName("download_url") val downloadUrl: String? = null,
    @SerialName("preview_url") val previewUrl: String? = null,
    @SerialName("thumbnail_url") val thumbnailUrl: String? = null,
    val previewable: Boolean? = null,
    @SerialName("processing_preview") val processingPreview: Boolean? = null,
    @SerialName("attachable_sgid") val attachableSgid: String? = null,
    val sgid: String? = null,
    @SerialName("status_url") val statusUrl: String? = null,
    val key: String? = null
)
