package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * UpdateQuestionNotificationSettingsResponseContent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class UpdateQuestionNotificationSettingsResponseContent(
    val responding: Boolean? = null,
    val subscribed: Boolean? = null
)
