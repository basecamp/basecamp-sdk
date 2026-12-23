package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The people on a project, by group, for drawing a row of avatars. Only the
 * team is sent: the project's clients are not in it. Absent on BC4.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ProjectPeople(
    val team: ProjectTeam
)
