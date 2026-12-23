package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A person as a project's team sample renders them: id, name and avatar only.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ProjectTeamPerson(
    val id: Long,
    val name: String,
    @SerialName("avatar_url") val avatarUrl: String
)
