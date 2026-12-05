package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * RecordingParent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class RecordingParent(
    val id: Long,
    val title: String,
    val type: RecordingType,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    val bucket: RecordingBucket? = null
)
