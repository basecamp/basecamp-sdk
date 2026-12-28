@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.serialization.FlexibleLongSerializer
import kotlinx.serialization.ExperimentalSerializationApi
import kotlinx.serialization.KeepGeneratedSerializer
import com.basecamp.sdk.serialization.OnePassPersonSerializer

/**
 * Person entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@OptIn(ExperimentalSerializationApi::class)
@KeepGeneratedSerializer
@Serializable(with = PersonSerializer::class)
data class Person(
    @Serializable(with = FlexibleLongSerializer::class)
    val id: Long,
    /**
     * When the id arrives as a word (`"basecamp"`, `"campfire"`), [id] is 0 and this
     * holds the word. Null when the id is a number.
     */
    @SerialName("system_label") val systemLabel: String? = null,
    val name: String,
    @SerialName("attachable_sgid") val attachableSgid: String? = null,
    @SerialName("email_address") val emailAddress: String? = null,
    @SerialName("personable_type") val personableType: String? = null,
    val title: String? = null,
    val bio: String? = null,
    /**
     * Alias of `bio` introduced in BC5. BC3 emits both keys with identical content;
     * older BC4 responses may omit `tagline`. Prefer `bio` for cross-version reads.
     */
    val tagline: String? = null,
    val location: String? = null,
    @SerialName("created_at") val createdAt: Instant? = null,
    @SerialName("updated_at") val updatedAt: Instant? = null,
    val admin: Boolean? = null,
    val owner: Boolean? = null,
    val client: Boolean? = null,
    val employee: Boolean? = null,
    /** The person's time zone, as an IANA name such as `America/Chicago`. */
    @SerialName("time_zone") val timeZone: String? = null,
    @SerialName("avatar_url") val avatarUrl: String? = null,
    val company: PersonCompany? = null,
    @SerialName("can_manage_projects") val canManageProjects: Boolean? = null,
    @SerialName("can_manage_people") val canManagePeople: Boolean? = null,
    /**
     * Whether this person's company has Pings turned on. It doesn't say whether
     * you may ping them: `ListPingablePeople` lists the people you can.
     */
    @SerialName("can_ping") val canPing: Boolean? = null,
    @SerialName("can_access_timesheet") val canAccessTimesheet: Boolean? = null,
    @SerialName("can_access_hill_charts") val canAccessHillCharts: Boolean? = null,
    /**
     * When the person was removed from the account. Absent for anyone who
     * hasn't been.
     */
    @SerialName("tombstoned_at") val tombstonedAt: Instant? = null,
    @SerialName("out_of_office") val outOfOffice: PersonOutOfOffice? = null,
    val boss: PersonBoss? = null
)

/** [Person]'s serializer: the generated one, labelling a system actor in the same pass. */
@OptIn(ExperimentalSerializationApi::class)
internal object PersonSerializer : OnePassPersonSerializer<Person>(Person.generatedSerializer()) {
    override fun withSystemLabel(value: Person, systemLabel: String?): Person =
        value.copy(systemLabel = systemLabel)
}
