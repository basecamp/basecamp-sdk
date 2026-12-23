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
    /**
     * Whether a Ping with exactly these people already exists, the one
     * CreatePing returns unless `new_group` is true.
     */
    val forkable: Boolean,
    /** Other group Pings with all of these people in them. */
    val matches: List<PingGroupMatch>
)
