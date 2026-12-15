package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * MyAssignmentProject entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class MyAssignmentProject(
    val id: Long,
    val name: String,
    @SerialName("app_url") val appUrl: String,
    val starred: Boolean,
    val lists: List<MyAssignmentProjectList>
)
