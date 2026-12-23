package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A message category (type) as rendered by the shared recordings/_category
 * partial: id, display name, and icon. Present on categorized Message
 * recordings.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class RecordingCategory(
    val id: Long,
    val name: String,
    val icon: String? = null
)
