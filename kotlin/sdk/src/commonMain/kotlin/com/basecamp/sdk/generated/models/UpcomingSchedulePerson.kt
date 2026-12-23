package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A person as the calendar partials render them: id, name and avatar only.
 *
 * `schedules/calendar/_person.json.jbuilder` delegates to
 * `people/_person_minimal.json.jbuilder`, the same three-key partial that
 * MyAssignmentAssignee and OutOfOfficePerson already model separately from the
 * full Person projection. Reusing Person here would decode — its only @required members are id and name — but would advertise two dozen members
 * this report never sends.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UpcomingSchedulePerson(
    val id: Long,
    val name: String,
    @SerialName("avatar_url") val avatarUrl: String
)
