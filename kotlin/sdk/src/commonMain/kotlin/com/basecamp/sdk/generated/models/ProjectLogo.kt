package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The project's logo, included only in single-project responses when attached.
 * Project lists and home responses omit it. Absent logos omit this member, not null.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ProjectLogo(
    /**
     * An authenticated API-host URL that redirects to storage, not a public image link.
     * Use the SDK's authenticated download helper rather than an image element.
     */
    val url: String
)
