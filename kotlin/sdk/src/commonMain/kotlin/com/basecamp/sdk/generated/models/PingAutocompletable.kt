package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * One entry of a people picker, as bc3's `Autocompletables::PeopleSerializer`
 * renders it for the Pings picker (ListPingAutocompletables) and a project's
 * mention and assignee pickers (ListProjectAutocompletables). Which keys are
 * present depends on `type`; see ListPingAutocompletables.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class PingAutocompletable(
    /** `person`, `group` or `circle`. */
    val type: String,
    /**
     * What a picker sends back: an integer person id for `person`, a string
     * for `group` (`"1,2,3"`) and `circle` (`"circle:<id>"`). Raw JSON
     * because its type changes with `type`.
     */
    val value: JsonElement,
    /**
     * Display name. For a group or a named Ping it ends in the member count,
     * `"Design (4)"`.
     */
    val name: String,
    @SerialName("avatar_url") val avatarUrl: String,
    /** 1 for people, 2 for groups and Pings; only with include_circle_entries. */
    val rank: Int? = null,
    /** Person only. */
    val client: Boolean? = null,
    /** Person only: true for an agent. */
    val agent: Boolean? = null,
    /** Person only. */
    val employee: Boolean? = null,
    /** Person only; `null` when the person has no company. */
    @SerialName("company_id") val companyId: Long? = null,
    /** Person only; `null` when the person has no company. */
    @SerialName("company_name") val companyName: String? = null,
    val mentionable: PingAutocompletableMentionable? = null,
    /** Person only: `removed` for a deleted person, else absent. */
    val status: String? = null,
    @SerialName("out_of_office") val outOfOffice: PingAutocompletableOutOfOffice? = null,
    /** Circle only: the names of the Ping's other people, comma-separated. */
    val description: String? = null,
    /** Circle only: the Ping's path in the web sidebar, not a full URL. */
    val url: String? = null
)
