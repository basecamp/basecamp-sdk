package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetNavigationAssignments response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetNavigationAssignmentsResponseContent(
    /** Prioritized assignments, in Up Next order; each carries priority_recording_id. */
    val priorities: List<MyAssignment>,
    /** Up to ten other assignments: due recently or soon, then undated. */
    @SerialName("non_priorities") val nonPriorities: List<MyAssignment>
)
