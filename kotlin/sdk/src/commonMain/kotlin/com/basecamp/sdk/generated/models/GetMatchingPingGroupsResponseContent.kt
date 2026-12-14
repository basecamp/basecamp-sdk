package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetMatchingPingGroups response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetMatchingPingGroupsResponseContent(
    val forkable: Boolean,
    val matches: List<PingGroupMatch>
)
