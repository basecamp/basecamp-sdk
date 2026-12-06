package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * AccountSettings entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class AccountSettings(
    @SerialName("company_hq_enabled") val companyHqEnabled: Boolean? = null,
    @SerialName("teams_enabled") val teamsEnabled: Boolean? = null,
    @SerialName("projects_enabled") val projectsEnabled: Boolean? = null
)
