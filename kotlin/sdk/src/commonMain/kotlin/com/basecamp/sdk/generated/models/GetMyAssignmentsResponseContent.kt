package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetMyAssignments response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetMyAssignmentsResponseContent(
    val priorities: List<MyAssignment>? = null,
    @SerialName("non_priorities") val nonPriorities: List<MyAssignment>? = null
)
