package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a CreateDirectUpload response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CreateDirectUploadResponseContent(
    val id: Long,
    /**
     * The sgid to upload the file to, and to embed the attachment by. It can
     * upload the file for 24 hours, and never expires as an embed handle.
     */
    @SerialName("attachable_sgid") val attachableSgid: String,
    @SerialName("direct_upload") val directUpload: DirectUploadTarget,
    val filename: String? = null,
    @SerialName("content_type") val contentType: String? = null,
    @SerialName("byte_size") val byteSize: Long? = null,
    val previewable: Boolean? = null,
    @SerialName("preview_status_url") val previewStatusUrl: String? = null
)
