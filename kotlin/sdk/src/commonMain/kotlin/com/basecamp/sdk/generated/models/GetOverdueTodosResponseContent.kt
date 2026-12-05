package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetOverdueTodos response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetOverdueTodosResponseContent(
    @SerialName("under_a_week_late") val underAWeekLate: List<Todo>? = null,
    @SerialName("over_a_week_late") val overAWeekLate: List<Todo>? = null,
    @SerialName("over_a_month_late") val overAMonthLate: List<Todo>? = null,
    @SerialName("over_three_months_late") val overThreeMonthsLate: List<Todo>? = null
)
