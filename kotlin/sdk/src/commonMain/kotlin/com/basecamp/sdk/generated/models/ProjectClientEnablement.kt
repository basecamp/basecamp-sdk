package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The project's client-enablement state after a toggle.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ProjectClientEnablement(
    @SerialName("clients_enabled") val clientsEnabled: Boolean
)
