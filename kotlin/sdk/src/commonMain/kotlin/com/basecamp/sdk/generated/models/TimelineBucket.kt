package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A timeline event's project: id, name and its two URLs, without the type a
 * recording's bucket carries.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class TimelineBucket(
    val id: Long,
    val name: String,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null
)
