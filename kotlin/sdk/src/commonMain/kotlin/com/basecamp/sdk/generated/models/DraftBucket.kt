package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The project a draft lives in (drafts-specific projection: id, name, app_url).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class DraftBucket(
    val id: Long,
    val name: String,
    @SerialName("app_url") val appUrl: String
)
