package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The team on a project: how many there are, and the first few to draw.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ProjectTeam(
    /** Everyone on the team, however many `sample` holds. */
    val count: Int,
    /**
     * The first people on the team, up to 20. ListProjectPeople pages through
     * everyone with access to the project, its clients included.
     */
    val sample: List<ProjectTeamPerson>
)
