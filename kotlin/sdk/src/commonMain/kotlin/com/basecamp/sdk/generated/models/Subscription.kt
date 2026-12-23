package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Subscription entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Subscription(
    val subscribed: Boolean,
    val count: Int,
    /**
     * This subscription resource's own URL, the same link a recording's
     * `subscription_url` carries.
     */
    val url: String,
    val subscribers: List<Person>? = null
) {
    /** [url] as a typed [SubscriptionLink] (SPEC.md §24), for the `…ByLink` methods. */
    val subscriptionLink: SubscriptionLink get() = SubscriptionLink(url)
}
