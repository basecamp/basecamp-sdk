package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * PingAutocompletable entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PingAutocompletable(
    val type: String,
    val value: JsonElement,
    val name: String,
    @SerialName("avatar_url") val avatarUrl: String,
    val rank: Int? = null,
    val client: Boolean? = null,
    val agent: Boolean? = null,
    val employee: Boolean? = null,
    @SerialName("company_id") val companyId: Long? = null,
    @SerialName("company_name") val companyName: String? = null,
    val mentionable: PingAutocompletableMentionable? = null,
    val status: String? = null,
    @SerialName("out_of_office") val outOfOffice: PingAutocompletableOutOfOffice? = null,
    val description: String? = null,
    val url: String? = null
)
