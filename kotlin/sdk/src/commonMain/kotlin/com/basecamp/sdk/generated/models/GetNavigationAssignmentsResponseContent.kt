package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * GetNavigationAssignmentsResponseContent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetNavigationAssignmentsResponseContent(
    val priorities: List<MyAssignment>,
    @SerialName("non_priorities") val nonPriorities: List<MyAssignment>
)
