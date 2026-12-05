@file:kotlinx.serialization.UseSerializers(com.basecamp.sdk.serialization.WireInstantSerializer::class)

package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlin.time.Instant
import com.basecamp.sdk.CalendarDate

/**
 * Account entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Account(
    val id: Long,
    val name: String,
    @SerialName("created_at") val createdAt: Instant,
    @SerialName("updated_at") val updatedAt: Instant,
    @SerialName("owner_name") val ownerName: String? = null,
    val active: Boolean? = null,
    val trial: Boolean? = null,
    @SerialName("trial_ends_on") val trialEndsOn: CalendarDate? = null,
    val frozen: Boolean? = null,
    val paused: Boolean? = null,
    val limits: AccountLimits? = null,
    val subscription: AccountSubscription? = null,
    val settings: AccountSettings? = null,
    val logo: AccountLogo? = null
)
