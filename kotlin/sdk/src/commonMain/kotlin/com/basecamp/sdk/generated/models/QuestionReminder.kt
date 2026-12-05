@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * QuestionReminder entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class QuestionReminder(
    @SerialName("reminder_id") val reminderId: Long? = null,
    @SerialName("remind_at") val remindAt: Instant? = null,
    @SerialName("group_on") val groupOn: CalendarDate? = null,
    val question: Question? = null
)
