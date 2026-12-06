package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * AccountSubscription entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class AccountSubscription(
    @SerialName("short_name") val shortName: String? = null,
    @SerialName("proper_name") val properName: String? = null,
    @SerialName("project_limit") val projectLimit: Int? = null,
    val teams: Boolean? = null,
    val clients: Boolean? = null,
    val templates: Boolean? = null,
    val logo: Boolean? = null,
    val timesheet: Boolean? = null
)
