package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * PingAutocompletableMentionable entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PingAutocompletableMentionable(
    val sgid: String,
    val gid: String,
    val name: String,
    /** Always `person`. */
    val type: String
)
