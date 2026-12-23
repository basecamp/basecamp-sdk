package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * A move or copy of a recording into another project, as MoveRecording,
 * CopyRecording and GetFiling answer it.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class Filing(
    val id: Long,
    val status: FilingStatus,
    /** Move|Copy */
    val type: String,
    @SerialName("source_recording_id") val sourceRecordingId: Long,
    /** The filing's own API URL, for polling. */
    val url: String,
    @SerialName("destination_recording") val destinationRecording: FilingDestinationRecording? = null
)
