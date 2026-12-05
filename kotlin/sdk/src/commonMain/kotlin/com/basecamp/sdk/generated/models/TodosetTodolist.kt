package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * TodosetTodolist entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class TodosetTodolist(
    val id: Long,
    val title: String,
    val description: String?,
    val completed: Boolean,
    @SerialName("completed_ratio") val completedRatio: String,
    val url: String,
    @SerialName("app_url") val appUrl: String
)
