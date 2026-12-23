package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A minted stream ticket. `url` already carries the ticket in its query
 * string; connect to it verbatim.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class CreateStreamTicketResponseContent(
    /** The signed ticket — an opaque bearer credential, never parsed or logged. */
    val ticket: String,
    /**
     * Ticket lifetime in seconds (about 120). Server-owned: expiry is arbitrated
     * by the server, so mint fresh per connection rather than scheduling on it.
     */
    @SerialName("expires_in") val expiresIn: Int,
    /**
     * The exact WebSocket URL to connect to, ticket included. Sensitive because
     * it embeds the ticket.
     */
    val url: String
) {
    /** Renders every redacted member as [REDACTED] (SPEC.md §9). */
    override fun toString(): String =
        "CreateStreamTicketResponseContent(ticket=${if (ticket.isEmpty()) ticket else "[REDACTED]"}, expiresIn=${expiresIn}, url=${if (url.isEmpty()) url else "[REDACTED]"})"
}
