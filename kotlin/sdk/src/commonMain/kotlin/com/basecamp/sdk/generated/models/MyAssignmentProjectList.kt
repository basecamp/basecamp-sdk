package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * MyAssignmentProjectList entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class MyAssignmentProjectList(
    val id: Long,
    val type: RecordingType,
    val title: String,
    @SerialName("app_url") val appUrl: String,
    val assignments: List<MyAssignment>
)
