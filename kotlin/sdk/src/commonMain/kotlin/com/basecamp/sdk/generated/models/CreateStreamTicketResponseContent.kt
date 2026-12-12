package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a CreateStreamTicket response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CreateStreamTicketResponseContent(
    val ticket: String,
    @SerialName("expires_in") val expiresIn: Int,
    val url: String
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "CreateStreamTicketResponseContent(ticket=${if (ticket.isEmpty()) ticket else "[REDACTED]"}, expiresIn=${expiresIn}, url=${if (url.isEmpty()) url else "[REDACTED]"})"
}
