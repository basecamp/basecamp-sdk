package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * SearchMetadata entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class SearchMetadata(
    @SerialName("recording_search_types") val recordingSearchTypes: List<SearchType>,
    @SerialName("file_search_types") val fileSearchTypes: List<SearchType>,
    @SerialName("default_creator_label") val defaultCreatorLabel: String,
    @SerialName("default_bucket_label") val defaultBucketLabel: String,
    @SerialName("default_circle_label") val defaultCircleLabel: String,
    @SerialName("default_file_type_label") val defaultFileTypeLabel: String,
    @SerialName("default_type_label") val defaultTypeLabel: String
)
