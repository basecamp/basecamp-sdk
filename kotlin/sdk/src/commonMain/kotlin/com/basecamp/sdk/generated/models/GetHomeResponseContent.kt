package com.basecamp.sdk.generated.models

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * The body of a GetHome response.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
@Serializable
data class GetHomeResponseContent(
    /** Pinned projects, then recently visited ones. */
    val projects: List<Project>,
    /** The current user's folders. */
    val stacks: List<Folder>,
    /** Bucket ids of the home screen's top-level items, projects and folders, in display order. */
    @SerialName("ordered_root_bucket_ids") val orderedRootBucketIds: List<Long>
)
