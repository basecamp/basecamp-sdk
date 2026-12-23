@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant

/**
 * A group Ping GetMatchingPingGroups offers. A Ping without its Campfire, links
 * and bookmark; GetPing reads the rest by `id`.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PingGroupMatch(
    /** The Ping's id, which is also its bucket's id. */
    val id: Long,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    /**
     * The Ping's name for the caller: its given name when `named`, else the
     * names of the other people in it.
     */
    val title: String,
    /** Whether someone gave the Ping a name. */
    val named: Boolean,
    @SerialName("avatar_url") val avatarUrl: String,
    val url: String,
    @SerialName("app_url") val appUrl: String,
    /** The people in the Ping other than the caller. */
    val people: List<Person>,
    /** The Ping's own image, present only when one was uploaded. */
    @SerialName("image_url") val imageUrl: String? = null
)
