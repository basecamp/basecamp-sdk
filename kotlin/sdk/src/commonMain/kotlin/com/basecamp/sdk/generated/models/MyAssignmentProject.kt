package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * One project's slice of a by-project assignment list. The same project can
 * come again at the start of the next page with the rest of its lists; merge
 * by `id`. Every key is emitted unconditionally, so all are required.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class MyAssignmentProject(
    val id: Long,
    val name: String,
    @SerialName("app_url") val appUrl: String,
    /** Whether the current user starred the project. Always false for an agent. */
    val starred: Boolean,
    val lists: List<MyAssignmentProjectList>
)
