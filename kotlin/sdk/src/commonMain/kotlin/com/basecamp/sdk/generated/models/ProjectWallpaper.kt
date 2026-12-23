package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The project's wallpaper, included only in single-project responses when attached.
 * Project lists and home responses omit it.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class ProjectWallpaper(
    /**
     * An authenticated API-host URL that redirects to the wallpaper image in storage, not a public image link.
     * Use the SDK's authenticated download helper instead of placing this URL directly in an image element.
     */
    val url: String,
    /** fill|tile */
    val mode: String
)
