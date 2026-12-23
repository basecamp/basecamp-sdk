package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A person as bc3's `people/_person_minimal.json.jbuilder` renders them —
 * the same three-key partial behind UpcomingSchedulePerson and
 * MyAssignmentAssignee. All three keys are emitted unconditionally, so all
 * three are required.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class OutOfOfficePerson(
    val id: Long,
    val name: String,
    @SerialName("avatar_url") val avatarUrl: String
)
