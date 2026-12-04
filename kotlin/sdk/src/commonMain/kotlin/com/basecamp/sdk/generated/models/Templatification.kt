package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * Templatification entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Templatification(
    val id: Long,
    val status: FilingStatus,
    @SerialName("source_recording_id") val sourceRecordingId: Long,
    val url: String,
    @SerialName("destination_todolist") val destinationTodolist: Todolist? = null,
    @SerialName("destination_card_table") val destinationCardTable: CardTable? = null
)
