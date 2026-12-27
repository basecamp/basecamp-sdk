package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The person a personal agent works for. Basecamp shows their face on the
 * agent's avatar.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PersonBoss(
    val id: Long,
    val name: String
)
