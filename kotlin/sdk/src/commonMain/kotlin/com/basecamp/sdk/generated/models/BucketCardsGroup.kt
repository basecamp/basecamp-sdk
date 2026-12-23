package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * One project's slice of a filtered card listing: the parent project and the
 * matching cards (each carrying its steps).
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class BucketCardsGroup(
    val bucket: RecordingBucket,
    val cards: List<Card>
)
