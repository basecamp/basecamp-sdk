package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * GetHomeResponseContent entity from the Basecamp API.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetHomeResponseContent(
    val projects: List<Project>,
    val stacks: List<Folder>,
    @SerialName("ordered_root_bucket_ids") val orderedRootBucketIds: List<Long>
)
