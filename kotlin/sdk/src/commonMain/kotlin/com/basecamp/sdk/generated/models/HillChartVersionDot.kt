package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A todolist's place on the hill in one progress update.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class HillChartVersionDot(
    /** The todolist's full name at the time of the update. */
    val label: String,
    val color: String,
    /** Position on the same 0–100 scale as the hill chart's dots. */
    val position: Int,
    /**
     * The todolist's ID, or null when it has since been permanently deleted
     * or moved to another project; `url` and `app_url` are then omitted.
     */
    val id: Long? = null,
    val url: String? = null,
    @SerialName("app_url") val appUrl: String? = null
)
