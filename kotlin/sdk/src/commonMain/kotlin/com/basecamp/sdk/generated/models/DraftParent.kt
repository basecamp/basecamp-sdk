package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The parent recording a draft is filed under (id, title, app_url).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class DraftParent(
    val id: Long,
    val title: String,
    @SerialName("app_url") val appUrl: String
)
